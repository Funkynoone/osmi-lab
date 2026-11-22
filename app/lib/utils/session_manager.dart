import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'reliable_writer.dart';

/// Result of [SessionManager.requestFormulaEmail].
class EmailRequest {
  /// Identifies this request; the script echoes it back as
  /// emailProcessedRequestId once the email has been sent.
  final String requestId;

  /// False if the request is still queued on this tablet (e.g. no wifi).
  final bool saved;
  const EmailRequest(this.requestId, this.saved);
}

/// Thrown by [SessionManager.registerParticipant] when the session document
/// could not be created after all retries. [docId] is the id that was used, so
/// a retry can reuse it and cannot create a duplicate session.
class SessionRegistrationException implements Exception {
  final String message;
  final String docId;
  const SessionRegistrationException(this.message, this.docId);

  @override
  String toString() => 'SessionRegistrationException: $message';
}

class SessionManager {
  static final _fs = FirebaseFirestore.instance;
  static const _col = 'sessions';

  /// Timeout + retry + pending-queue layer used by every write below.
  static final ReliableWriter writer = ReliableWriter(
    write: (docId, fields) => FirebaseFirestore.instance
        .collection(_col)
        .doc(docId)
        .update(Map<Object, Object?>.from(fields)),
    // The document no longer exists (e.g. deleted from the dashboard): no
    // retry can ever succeed, so such writes are dropped, not queued.
    // permission-denied and everything else stay queued.
    isPermanentError: (e) => e is FirebaseException && e.code == 'not-found',
  );

  /// Retries every queued write. True when nothing is left pending.
  static Future<bool> flushPending() => writer.flushPending();

  static int get pendingCount => writer.pendingCount;
  static String? get lastError => writer.lastError;

  static Future<bool> _save(
    String sessionId,
    Map<String, Object?> fields,
    String label,
  ) {
    if (sessionId.isEmpty) {
      writer.recordError('$label: no session id, nothing was saved');
      return Future.value(false);
    }
    return writer.write(sessionId, fields);
  }

  // ── Real-time stream of all active participants ──────────────────────────────

  static Stream<List<Map<String, dynamic>>> getActiveParticipants() {
    return _fs
        .collection(_col)
        .where('active', isEqualTo: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => {'id': doc.id, ...doc.data()})
            .toList());
  }

  // ── Find a resumable session for a participant (same day, not finished) ─────

  static Future<Map<String, dynamic>?> findResumableSession({
    required String participantName,
  }) async {
    try {
      final snap =
          await _fs.collection(_col).where('active', isEqualTo: true).get();
      final now = DateTime.now();
      for (final doc in snap.docs) {
        final data = doc.data();
        final name = data['participantName'] as String? ?? '';
        if (name.toLowerCase() != participantName.toLowerCase()) continue;
        if (data['participantFinished'] == true) continue;
        final ts = data['timestamp'];
        if (ts is! Timestamp) continue;
        final d = ts.toDate();
        if (d.year != now.year || d.month != now.month || d.day != now.day) {
          continue;
        }
        return {'id': doc.id, ...data};
      }
      return null;
    } catch (e) {
      debugPrint('SessionManager.findResumableSession error: $e');
      return null;
    }
  }

  // ── Register a new participant; returns the Firestore doc ID ────────────────
  // Throws [SessionRegistrationException] if the document could not be created.
  // Pass the exception's docId as [retryId] when retrying, so the same document
  // is written again (idempotent) rather than a second one being created.

  static Future<String> registerParticipant({
    required String participantName,
    String? retryId,
  }) async {
    final ref = retryId != null
        ? _fs.collection(_col).doc(retryId)
        : _fs.collection(_col).doc();
    final ok = await writer.tryWithRetry(() => ref.set({
          'participantName': participantName,
          'active': true,
          'masterFormula': {},
          'masterFinished': false,
          'emailSent': false,
          'chosenBase': '',
          'materialCategories': {},
          'materialRatings': {},
          'accordAnswers': {},
          'colorAssociations': {},
          'timestamp': FieldValue.serverTimestamp(),
        }));
    if (!ok) {
      throw SessionRegistrationException(
        writer.lastError ?? 'Could not create session',
        ref.id,
      );
    }
    return ref.id;
  }

  // ── Save the chosen base to Firestore ───────────────────────────────────────

  static Future<bool> saveChosenBase({
    required String sessionId,
    required String chosenBase,
  }) {
    return _save(sessionId, {'chosenBase': chosenBase}, 'saveChosenBase');
  }

  // ── Save material categories + ratings (called from bottom sheet Done) ──────

  static Future<bool> saveMaterialProgress({
    required String sessionId,
    required String material,
    required List<String> categories,
    required int rating,
  }) {
    return _save(
      sessionId,
      {
        'materialCategories.$material': categories,
        'materialRatings.$material': rating,
      },
      'saveMaterialProgress',
    );
  }

  // ── Save a single accord answer ─────────────────────────────────────────────

  static Future<bool> saveAccordAnswer({
    required String sessionId,
    required String accord,
    required String answer,
  }) {
    return _save(
      sessionId,
      {'accordAnswers.$accord': answer},
      'saveAccordAnswer',
    );
  }

  // ── Save all color associations (called after last color confirmed) ──────────

  static Future<bool> saveColorAssociations({
    required String sessionId,
    required Map<String, Color> colors,
  }) {
    final serialized = colors.map(
      (k, v) => MapEntry(
        k,
        '#${v.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
      ),
    );
    return _save(
      sessionId,
      {'colorAssociations': serialized},
      'saveColorAssociations',
    );
  }

  // ── Write base ingredients into masterFormula on base selection ─────────────

  static Future<bool> writeBaseToMasterFormula({
    required String sessionId,
    required Map<String, double> baseGrams,
  }) {
    return _save(
      sessionId,
      {
        'masterFormula': baseGrams,
        'formulaUpdatedAt': FieldValue.serverTimestamp(),
      },
      'writeBaseToMasterFormula',
    );
  }

  // ── Push formula grams to a participant's session doc ───────────────────────

  static Future<bool> updateParticipantFormula({
    required String sessionId,
    required Map<String, double> formulaGrams,
  }) {
    return _save(
      sessionId,
      {
        'masterFormula': formulaGrams,
        'formulaUpdatedAt': FieldValue.serverTimestamp(),
      },
      'updateParticipantFormula',
    );
  }

  // ── Save normalised percentages ─────────────────────────────────────────────

  static Future<bool> saveFormulaPercentages({
    required String sessionId,
    required Map<String, double> percentages,
  }) {
    return _save(
      sessionId,
      {'formulaPercentages': percentages},
      'saveFormulaPercentages',
    );
  }

  // ── Master tablet: signal formula finished (sets masterFinished flag only) ───

  static Future<bool> finishParticipantFormula({
    required String sessionId,
  }) {
    return _save(
      sessionId,
      {
        'masterFinished': true,
        'finishedAt': FieldValue.serverTimestamp(),
      },
      'finishParticipantFormula',
    );
  }

  // ── Participant tablet: write formula + percentages + masterFinished ─────────
  // Always call this with the masterFormula read from Firebase — never local state.

  static Future<bool> finishFormula({
    required String sessionId,
    required Map<String, double> formulaGrams,
    required Map<String, double> formulaPercentages,
  }) {
    return _save(
      sessionId,
      {
        'formulaGrams': formulaGrams,
        'formulaPercentages': formulaPercentages,
        'masterFinished': true,
        'finishedAt': FieldValue.serverTimestamp(),
      },
      'finishFormula',
    );
  }

  // ── Save perfume name + date chosen on the naming screen ────────────────────

  static Future<bool> savePerfumeName({
    required String sessionId,
    required String perfumeName,
  }) {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return _save(
      sessionId,
      {'perfumeName': perfumeName, 'date': today},
      'savePerfumeName',
    );
  }

  // ── One-shot write when participant sends email and completes session ─────────

  static Future<bool> markParticipantDone({
    required String sessionId,
    required String participantEmail,
  }) {
    return _save(
      sessionId,
      {
        'emailSent': true,
        'participantEmail': participantEmail,
        'participantFinished': true,
        'participantFinishedAt': FieldValue.serverTimestamp(),
      },
      'markParticipantDone',
    );
  }

  // ── Mark participant as having finished their session ───────────────────────

  static Future<bool> markParticipantFinished({
    required String sessionId,
    String? participantEmail,
  }) {
    return _save(
      sessionId,
      {
        'participantFinished': true,
        'participantEmail': participantEmail ?? '',
        'participantFinishedAt': FieldValue.serverTimestamp(),
      },
      'markParticipantFinished',
    );
  }

  // ── Ask the Apps Script email queue to send the formula email ───────────────
  // Emails are no longer sent from the app. This writes a request onto the
  // session; apps_script/Code.gs sends it from the studio Gmail within about a
  // minute, to the participantEmail written here, and updates emailStatus.
  // [EmailRequest.saved] is false if the write is still waiting in the pending
  // queue (it will be retried automatically).

  static Future<EmailRequest> requestFormulaEmail({
    required String sessionId,
    required String email,
  }) async {
    final requestId = _newRequestId();
    final saved = await _save(
      sessionId,
      {
        'participantEmail': email.trim(),
        'emailRequested': true,
        'requestId': requestId,
        'emailStatus': 'queued',
        'emailError': '',
        'emailAttempts': 0,
      },
      'requestFormulaEmail',
    );
    return EmailRequest(requestId, saved);
  }

  static String _newRequestId() {
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final random = Random.secure().nextInt(1 << 32).toRadixString(36);
    return '$time-$random';
  }

  /// Live view of one session document (null data if it does not exist).
  static Stream<Map<String, dynamic>?> watchSession(String sessionId) {
    return _fs.collection(_col).doc(sessionId).snapshots().map((s) => s.data());
  }

  // ── Mark email as sent ───────────────────────────────────────────────────────
  // Superseded: the email script now sets emailSent / emailSentAt itself.

  static Future<bool> markEmailSent({required String sessionId}) {
    return _save(
      sessionId,
      {
        'emailSent': true,
        'emailSentAt': FieldValue.serverTimestamp(),
      },
      'markEmailSent',
    );
  }

  // ── Remove participant (soft-delete: sets active:false) ─────────────────────

  static Future<bool> removeParticipant({required String sessionId}) {
    return _save(sessionId, {'active': false}, 'removeParticipant');
  }
}
