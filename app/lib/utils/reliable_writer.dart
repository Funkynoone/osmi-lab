import 'dart:async';

import 'package:flutter/foundation.dart';

/// Performs one write of [fields] (field path -> value) to document [docId].
typedef DocWriter = Future<void> Function(
    String docId, Map<String, Object?> fields);

class _Pending {
  final String docId;
  final String field;
  final Object? value;
  final int version;
  const _Pending(this.docId, this.field, this.value, this.version);
}

/// Write layer with timeout, retry and an in-memory pending queue.
///
/// - [write] attempts a write up to [maxAttempts] times, each bounded by
///   [timeout], with increasing delays between attempts ([retryDelays]).
/// - A write that still fails is queued per (document id + field path). A newer
///   value for the same key replaces the older one. Entries are only removed
///   after they have been written successfully.
/// - [flushPending] retries everything queued. It also runs every
///   [flushInterval] while the queue is non-empty, and whenever another write
///   succeeds.
///
/// Errors for which [isPermanentError] returns true (e.g. Firestore "not-found"
/// because the document was deleted) can never succeed, so the write is logged
/// and dropped instead of being retried or queued. Every other error stays
/// queued.
///
/// Notifies listeners when the pending count or [lastError] changes.
class ReliableWriter extends ChangeNotifier {
  ReliableWriter({
    required DocWriter write,
    this.timeout = const Duration(seconds: 8),
    this.maxAttempts = 3,
    this.retryDelays = const [Duration(seconds: 1), Duration(seconds: 2)],
    this.flushInterval = const Duration(seconds: 15),
    bool Function(Object error)? isPermanentError,
  })  : _writer = write,
        _isPermanentError = isPermanentError ?? ((_) => false);

  final DocWriter _writer;
  final bool Function(Object error) _isPermanentError;
  final Duration timeout;
  final int maxAttempts;
  final List<Duration> retryDelays;
  final Duration flushInterval;

  final Map<String, _Pending> _pending = {};
  final Map<String, int> _latest = {};
  final Set<Future<bool>> _inFlight = {};

  int _version = 0;
  String? _lastError;
  DateTime? _pendingSince;
  Timer? _timer;
  Future<bool>? _flushFuture;
  bool _disposed = false;

  int _droppedWrites = 0;

  int get pendingCount => _pending.length;
  bool get hasPending => _pending.isNotEmpty;

  /// Number of logical writes (one per [write] call) still waiting, however
  /// many fields each touched. This is the "edits" count shown to the host.
  int get pendingEditCount => _pending.values.map((p) => p.version).toSet().length;

  /// Field writes discarded because they failed permanently (e.g. not-found).
  int get droppedWrites => _droppedWrites;
  String? get lastError => _lastError;

  /// When the queue last went from empty to non-empty; null while empty.
  DateTime? get pendingSince => _pendingSince;

  int pendingCountFor(String docId) =>
      _pending.values.where((p) => p.docId == docId).length;

  String _key(String docId, String field) => '$docId|$field';

  /// Records an error without a write attempt (e.g. a write that could not
  /// even be addressed).
  void recordError(Object error) {
    _lastError = error.toString();
    debugPrint('ReliableWriter error: $_lastError');
    _notify();
  }

  /// Writes [fields] to [docId]. Resolves true once the write has succeeded;
  /// false if every attempt failed, in which case the fields are queued and
  /// will be retried by [flushPending].
  Future<bool> write(String docId, Map<String, Object?> fields) {
    if (fields.isEmpty) return Future.value(true);
    final version = ++_version;
    var removed = false;
    for (final field in fields.keys) {
      final key = _key(docId, field);
      _latest[key] = version;
      if (_pending.remove(key) != null) removed = true;
    }
    if (removed) _queueChanged();

    final op = _run(docId, fields, version);
    _inFlight.add(op);
    op.whenComplete(() => _inFlight.remove(op));
    return op;
  }

  Map<String, Object?> _live(
      String docId, Map<String, Object?> fields, int version) {
    return {
      for (final e in fields.entries)
        if (_latest[_key(docId, e.key)] == version) e.key: e.value,
    };
  }

  Duration _delayFor(int attempt) => retryDelays.isEmpty
      ? Duration.zero
      : retryDelays[attempt < retryDelays.length
          ? attempt
          : retryDelays.length - 1];

  Future<bool> _run(
      String docId, Map<String, Object?> fields, int version) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      // Fields overwritten by a newer write are dropped: the newer write owns
      // them, and re-sending an old value could land after the new one.
      final live = _live(docId, fields, version);
      if (live.isEmpty) return true;
      try {
        await _writer(docId, live).timeout(timeout);
        _onWriteSucceeded();
        return true;
      } catch (e) {
        recordError(e);
        if (_isPermanentError(e)) {
          // Retrying cannot help and queueing would keep the write pending
          // forever: log and drop it.
          _droppedWrites += live.length;
          debugPrint('ReliableWriter: dropped write to $docId '
              '(${live.keys.join(', ')}) after permanent error: $e');
          return false;
        }
        if (attempt < maxAttempts - 1) {
          await Future<void>.delayed(_delayFor(attempt));
        }
      }
    }
    final live = _live(docId, fields, version);
    for (final e in live.entries) {
      _pending[_key(docId, e.key)] = _Pending(docId, e.key, e.value, version);
    }
    if (live.isNotEmpty) _queueChanged();
    return false;
  }

  /// Runs [op] with the same timeout and retry policy as [write], but without
  /// queueing. For operations that must not be replayed later (none today
  /// except where the caller owns the retry).
  Future<bool> tryWithRetry(Future<void> Function() op) async {
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        await op().timeout(timeout);
        return true;
      } catch (e) {
        recordError(e);
        if (attempt < maxAttempts - 1) {
          await Future<void>.delayed(_delayFor(attempt));
        }
      }
    }
    return false;
  }

  void _onWriteSucceeded() {
    if (_pending.isNotEmpty && _flushFuture == null) {
      unawaited(flushPending());
    }
  }

  /// Retries every queued write once. Also waits for writes that are already
  /// in progress. Resolves true when the queue is empty afterwards.
  Future<bool> flushPending() {
    return _flushFuture ??= _doFlush().whenComplete(() => _flushFuture = null);
  }

  Future<bool> _doFlush() async {
    if (_inFlight.isNotEmpty) {
      await Future.wait(
          _inFlight.toList().map((f) => f.catchError((Object _) => false)));
    }
    if (_pending.isEmpty) return true;

    final docIds = _pending.values.map((p) => p.docId).toSet();
    for (final docId in docIds) {
      // Rebuild from the live queue so a value replaced meanwhile is not stale.
      final entries =
          _pending.values.where((p) => p.docId == docId).toList();
      if (entries.isEmpty) continue;
      final fields = {for (final p in entries) p.field: p.value};
      try {
        await _writer(docId, fields).timeout(timeout);
        for (final p in entries) {
          final key = _key(p.docId, p.field);
          if (identical(_pending[key], p)) _pending.remove(key);
        }
      } catch (e) {
        recordError(e);
        if (_isPermanentError(e)) {
          var dropped = 0;
          for (final p in entries) {
            final key = _key(p.docId, p.field);
            if (identical(_pending[key], p)) {
              _pending.remove(key);
              dropped++;
            }
          }
          _droppedWrites += dropped;
          debugPrint('ReliableWriter: dropped $dropped queued write(s) to '
              '$docId after permanent error: $e');
        }
      }
    }
    _queueChanged();
    return _pending.isEmpty;
  }

  void _queueChanged() {
    if (_pending.isEmpty) {
      _pendingSince = null;
      _timer?.cancel();
      _timer = null;
    } else {
      _pendingSince ??= DateTime.now();
      _timer ??= Timer.periodic(flushInterval, (_) {
        if (_pending.isEmpty) {
          _timer?.cancel();
          _timer = null;
        } else {
          unawaited(flushPending());
        }
      });
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
