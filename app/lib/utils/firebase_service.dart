import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseService {
  static final _fs = FirebaseFirestore.instance;
  static const _col = 'sessions';

  /// BUG 1 FIX — Updates the EXISTING session document (never creates a new one).
  /// BUG 3 FIX — Uses materialRatings (Map<String,int>) instead of a flat starred list.
  static Future<void> updateSession({
    required String sessionId,
    required String perfumeName,
    required String date,
    required Map<String, int> materialRatings,
    required Map<String, double> formulaGrams,
    required Map<String, double> formulaPercentages,
    required String chosenBase,
    String? participantEmail,
  }) async {
    if (sessionId.isEmpty) return;
    await _fs.collection(_col).doc(sessionId).update({
      'perfumeName': perfumeName,
      'date': date,
      'materialRatings': materialRatings,
      'formulaGrams': formulaGrams,
      'formulaPercentages': formulaPercentages,
      'chosenBase': chosenBase,
      if (participantEmail != null && participantEmail.isNotEmpty)
        'participantEmail': participantEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Analytics: color statistics for a material ──────────────────────────────

  static Future<Map<String, dynamic>> getColorStats(
      String materialName) async {
    final snap = await _fs.collection(_col).get();
    final Map<String, int> colorCounts = {};
    int total = 0;

    for (final doc in snap.docs) {
      final data = doc.data();
      final Map colors = (data['colorAssociations'] as Map?) ?? {};
      if (colors.containsKey(materialName)) {
        final String hex = colors[materialName] as String;
        colorCounts[hex] = (colorCounts[hex] ?? 0) + 1;
        total++;
      }
    }

    return {'colorCounts': colorCounts, 'total': total};
  }
}
