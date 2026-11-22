import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:osmi_app/utils/reliable_writer.dart';

/// Stand-ins for FirebaseException codes (the writer itself knows no Firebase).
class NotFoundError implements Exception {
  @override
  String toString() => 'NotFoundError: no document to update';
}

class PermissionDeniedError implements Exception {
  @override
  String toString() => 'PermissionDeniedError';
}

/// A fake Firestore: records every write, and can be told to fail.
class FakeStore {
  final List<MapEntry<String, Map<String, Object?>>> calls = [];
  final Map<String, Map<String, Object?>> docs = {};
  final Set<String> deletedDocs = {}; // writes to these throw not-found
  bool permissionDenied = false; // every call throws permission-denied
  int failNext = 0; // fail this many upcoming calls
  bool offline = false; // fail every call
  bool hang = false; // never complete

  Future<void> write(String docId, Map<String, Object?> fields) async {
    calls.add(MapEntry(docId, Map.of(fields)));
    if (hang) return Completer<void>().future;
    if (deletedDocs.contains(docId)) throw NotFoundError();
    if (permissionDenied) throw PermissionDeniedError();
    if (offline) throw StateError('offline');
    if (failNext > 0) {
      failNext--;
      throw StateError('transient failure');
    }
    docs.putIfAbsent(docId, () => {}).addAll(fields);
  }
}

ReliableWriter makeWriter(
  FakeStore store, {
  Duration flushInterval = const Duration(hours: 1),
  Duration timeout = const Duration(milliseconds: 100),
}) {
  return ReliableWriter(
    write: store.write,
    timeout: timeout,
    maxAttempts: 3,
    retryDelays: const [Duration(milliseconds: 1), Duration(milliseconds: 2)],
    flushInterval: flushInterval,
    isPermanentError: (e) => e is NotFoundError,
  );
}

void main() {
  late FakeStore store;
  late ReliableWriter writer;

  setUp(() {
    store = FakeStore();
    writer = makeWriter(store);
  });

  tearDown(() => writer.dispose());

  group('retry', () {
    test('succeeds first time with one call and an empty queue', () async {
      final ok = await writer.write('d1', {'a': 1});
      expect(ok, isTrue);
      expect(store.calls.length, 1);
      expect(writer.pendingCount, 0);
      expect(store.docs['d1'], {'a': 1});
    });

    test('retries after failures and then succeeds (3 attempts total)',
        () async {
      store.failNext = 2;
      final ok = await writer.write('d1', {'a': 1});
      expect(ok, isTrue);
      expect(store.calls.length, 3);
      expect(writer.pendingCount, 0);
      expect(store.docs['d1'], {'a': 1});
    });

    test('gives up after 3 attempts, queues the write, keeps the last error',
        () async {
      store.offline = true;
      final ok = await writer.write('d1', {'a': 1, 'b': 2});
      expect(ok, isFalse);
      expect(store.calls.length, 3);
      expect(writer.pendingCount, 2); // one entry per field path
      expect(writer.hasPending, isTrue);
      expect(writer.lastError, contains('offline'));
      expect(writer.pendingSince, isNotNull);
    });

    test('a write that never completes times out and is queued', () async {
      store.hang = true;
      final ok = await writer.write('d1', {'a': 1});
      expect(ok, isFalse);
      expect(store.calls.length, 3);
      expect(writer.pendingCount, 1);
      expect(writer.lastError, contains('TimeoutException'));
    });

    test('tryWithRetry retries and reports success or failure', () async {
      var calls = 0;
      final ok = await writer.tryWithRetry(() async {
        calls++;
        if (calls < 3) throw StateError('nope');
      });
      expect(ok, isTrue);
      expect(calls, 3);

      calls = 0;
      final bad = await writer.tryWithRetry(() async {
        calls++;
        throw StateError('always');
      });
      expect(bad, isFalse);
      expect(calls, 3);
    });
  });

  group('queue', () {
    test('last write wins per document + field key', () async {
      store.offline = true;
      await writer.write('d1', {'rating': 1});
      await writer.write('d1', {'rating': 2});
      await writer.write('d1', {'rating': 3});
      expect(writer.pendingCount, 1);

      store.offline = false;
      store.calls.clear();
      expect(await writer.flushPending(), isTrue);
      expect(store.calls.length, 1);
      expect(store.docs['d1'], {'rating': 3});
    });

    test('different fields and documents are kept separately', () async {
      store.offline = true;
      await writer.write('d1', {'a': 1});
      await writer.write('d1', {'b': 2});
      await writer.write('d2', {'a': 9});
      expect(writer.pendingCount, 3);
      expect(writer.pendingCountFor('d1'), 2);
      expect(writer.pendingCountFor('d2'), 1);
    });

    test('flush clears the queue and writes one update per document',
        () async {
      store.offline = true;
      await writer.write('d1', {'a': 1});
      await writer.write('d1', {'b': 2});
      await writer.write('d2', {'c': 3});

      store.offline = false;
      store.calls.clear();
      final cleared = await writer.flushPending();

      expect(cleared, isTrue);
      expect(writer.pendingCount, 0);
      expect(writer.pendingSince, isNull);
      expect(store.calls.length, 2);
      expect(store.docs['d1'], {'a': 1, 'b': 2});
      expect(store.docs['d2'], {'c': 3});
    });

    test('a failed flush keeps everything queued (never drops a write)',
        () async {
      store.offline = true;
      await writer.write('d1', {'a': 1});
      final cleared = await writer.flushPending();
      expect(cleared, isFalse);
      expect(writer.pendingCount, 1);

      store.offline = false;
      expect(await writer.flushPending(), isTrue);
      expect(writer.pendingCount, 0);
      expect(store.docs['d1'], {'a': 1});
    });

    test('a newer successful write replaces an older queued value', () async {
      store.offline = true;
      await writer.write('d1', {'a': 'old'});
      expect(writer.pendingCount, 1);

      store.offline = false;
      final ok = await writer.write('d1', {'a': 'new'});
      expect(ok, isTrue);
      expect(writer.pendingCount, 0); // stale value must not be replayed
      expect(store.docs['d1'], {'a': 'new'});
    });

    test('a successful write triggers a flush of other pending writes',
        () async {
      store.offline = true;
      await writer.write('d1', {'a': 1});
      expect(writer.pendingCount, 1);

      store.offline = false;
      await writer.write('d1', {'b': 2}); // succeeds, should drain 'a' too
      await writer.flushPending(); // joins/awaits the triggered flush
      expect(writer.pendingCount, 0);
      expect(store.docs['d1'], {'a': 1, 'b': 2});
    });

    test('flush also waits for a write that is still in progress', () async {
      store.failNext = 1; // first attempt fails, retry succeeds
      final pending = writer.write('d1', {'a': 1});
      final cleared = await writer.flushPending();
      expect(cleared, isTrue);
      expect(await pending, isTrue);
      expect(store.docs['d1'], {'a': 1});
    });
  });

  group('permanent failure (not-found)', () {
    test('is dropped at once: no retries, not queued, error logged', () async {
      store.deletedDocs.add('gone');
      final ok = await writer.write('gone', {'a': 1, 'b': 2});
      expect(ok, isFalse);
      expect(store.calls.length, 1); // not retried
      expect(writer.pendingCount, 0); // not pending
      expect(writer.hasPending, isFalse);
      expect(writer.pendingSince, isNull);
      expect(writer.droppedWrites, 2);
      expect(writer.lastError, contains('NotFoundError'));
    });

    test('queued writes are dropped when a flush hits not-found, and the flush '
        'then reports nothing pending', () async {
      store.offline = true;
      await writer.write('d1', {'a': 1});
      await writer.write('d1', {'b': 2});
      expect(writer.pendingCount, 2);

      // The document is deleted while the writes are waiting.
      store.offline = false;
      store.deletedDocs.add('d1');
      final nothingPending = await writer.flushPending();

      expect(nothingPending, isTrue); // so no "not saved" checkpoint dialog
      expect(writer.pendingCount, 0);
      expect(writer.droppedWrites, 2);
      expect(writer.pendingSince, isNull);
    });

    test('does not affect other documents: they stay queued', () async {
      store.offline = true;
      await writer.write('gone', {'a': 1});
      await writer.write('alive', {'a': 2});
      expect(writer.pendingCount, 2);

      store.offline = true; // alive is still unreachable
      store.deletedDocs.add('gone');
      final nothingPending = await writer.flushPending();

      expect(nothingPending, isFalse);
      expect(writer.pendingCount, 1);
      expect(writer.pendingCountFor('alive'), 1);
      expect(writer.pendingCountFor('gone'), 0);
    });

    test('permission-denied stays queued and keeps retrying', () async {
      store.permissionDenied = true;
      final ok = await writer.write('d1', {'a': 1});
      expect(ok, isFalse);
      expect(store.calls.length, 3); // retried like any transient error
      expect(writer.pendingCount, 1);
      expect(writer.droppedWrites, 0);

      expect(await writer.flushPending(), isFalse);
      expect(writer.pendingCount, 1);
      expect(writer.droppedWrites, 0);

      store.permissionDenied = false;
      expect(await writer.flushPending(), isTrue);
      expect(store.docs['d1'], {'a': 1});
    });

    test('a later write to a deleted doc is dropped too', () async {
      store.deletedDocs.add('gone');
      await writer.write('gone', {'a': 1});
      await writer.write('gone', {'a': 2});
      expect(writer.pendingCount, 0);
      expect(writer.droppedWrites, 2);
    });
  });

  group('pending edit count (master banner)', () {
    test('counts logical writes, not the fields each one touched', () async {
      store.offline = true;
      await writer.write('d1', {'masterFormula': 1, 'formulaUpdatedAt': 2});
      await writer.write('d2', {'masterFinished': true, 'finishedAt': 3});
      await writer.write('d3', {'active': false});
      expect(writer.pendingCount, 5); // field entries
      expect(writer.pendingEditCount, 3); // edits

      store.offline = false;
      await writer.flushPending();
      expect(writer.pendingEditCount, 0);
    });

    test('a newer edit replaces the older one rather than adding to it',
        () async {
      store.offline = true;
      await writer.write('d1', {'masterFormula': 1, 'formulaUpdatedAt': 1});
      await writer.write('d1', {'masterFormula': 2, 'formulaUpdatedAt': 2});
      expect(writer.pendingEditCount, 1);
    });
  });

  group('auto flush and notifications', () {
    test('periodic flush drains the queue once the connection is back',
        () async {
      writer.dispose();
      writer = makeWriter(store, flushInterval: const Duration(milliseconds: 20));
      store.offline = true;
      await writer.write('d1', {'a': 1});
      expect(writer.pendingCount, 1);

      store.offline = false;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(writer.pendingCount, 0);
      expect(store.docs['d1'], {'a': 1});
    });

    test('notifies listeners when the queue or last error changes', () async {
      var notifications = 0;
      writer.addListener(() => notifications++);
      store.offline = true;
      await writer.write('d1', {'a': 1});
      final afterFail = notifications;
      expect(afterFail, greaterThan(0));

      store.offline = false;
      await writer.flushPending();
      expect(notifications, greaterThan(afterFail));
    });

    test('empty field map is a no-op success', () async {
      expect(await writer.write('d1', {}), isTrue);
      expect(store.calls, isEmpty);
    });
  });
}
