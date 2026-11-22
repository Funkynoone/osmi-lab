import 'package:flutter/material.dart';
import '../models/session_data.dart';
import '../utils/reliable_writer.dart';
import '../utils/session_manager.dart';

class SessionProvider extends ChangeNotifier {
  SessionProvider({ReliableWriter? writer})
      : _writer = writer ?? SessionManager.writer {
    _writer.addListener(notifyListeners);
  }

  final ReliableWriter _writer;
  SessionData _session = SessionData();

  SessionData get session => _session;

  // ── Write queue status (see ReliableWriter) ───────────────────────────────────

  /// Writes (document + field) still waiting to reach Firestore.
  int get pendingWriteCount => _writer.pendingCount;

  /// Pending writes that belong to this participant's session.
  int get pendingWriteCountForSession => _session.sessionId.isEmpty
      ? 0
      : _writer.pendingCountFor(_session.sessionId);

  /// When the pending queue last became non-empty; null while empty.
  DateTime? get pendingSince => _writer.pendingSince;

  /// Message of the most recent failed write attempt, if any.
  String? get lastWriteError => _writer.lastError;

  @override
  void dispose() {
    _writer.removeListener(notifyListeners);
    super.dispose();
  }

  void setName(String name) {
    _session.participantName = name;
    notifyListeners();
  }

  void setSessionId(String id) {
    _session.sessionId = id;
    notifyListeners();
  }

  void setMaterialCategories(String material, List<String> categories) {
    _session.materialCategories[material] = List.from(categories);
    notifyListeners();
  }

  void setMaterialRating(String material, int rating) {
    _session.materialRatings[material] = rating;
    _session.materialStars[material] = rating > 0; // keep bool in sync
    notifyListeners();
  }

  void setMaterialStar(String material, bool starred) {
    _session.materialStars[material] = starred;
    notifyListeners();
  }

  void setAccordAnswer(String accord, String answer) {
    _session.accordAnswers[accord] = answer;
    notifyListeners();
  }

  void setColorAssociation(String material, Color color) {
    _session.setColor(material, color);
    notifyListeners();
  }

  void setChosenBase(String base) {
    _session.chosenBase = base;
    notifyListeners();
  }

  void addFormulaGrams(String material, double grams) {
    final current = _session.formulaGrams[material] ?? 0.0;
    _session.formulaGrams[material] = current + grams;
    notifyListeners();
  }

  void setFormulaGrams(String material, double grams) {
    _session.formulaGrams[material] = grams;
    notifyListeners();
  }

  void removeFormulaMaterial(String material) {
    _session.formulaGrams.remove(material);
    notifyListeners();
  }

  void initBaseFormula() {
    final base = k4160Base;
    for (final entry in base.entries) {
      _session.formulaGrams[entry.key] = entry.value;
    }
    notifyListeners();
  }

  void setPerfumeName(String name) {
    _session.perfumeName = name;
    notifyListeners();
  }

  /// Raw solution grams added (what's physically in the bottle)
  double get totalGrams {
    return _session.formulaGrams.values.fold(0.0, (a, b) => a + b);
  }

  /// Effective pure-material grams (accounts for dilution)
  double effectiveGrams(String material) {
    final raw = _session.formulaGrams[material] ?? 0.0;
    return raw * dilutionOf(material);
  }

  double get totalEffectiveGrams {
    return _session.formulaGrams.keys
        .fold(0.0, (sum, m) => sum + effectiveGrams(m));
  }

  /// Percentage of pure material in final formula
  double percentageOf(String material) {
    final total = totalEffectiveGrams;
    if (total == 0) return 0;
    return effectiveGrams(material) / total * 100;
  }

  Map<String, double> get baseGrams => k4160Base;

  Map<String, double> get addedGrams {
    final base = baseGrams;
    final result = <String, double>{};
    for (final entry in _session.formulaGrams.entries) {
      if (!base.containsKey(entry.key)) {
        result[entry.key] = entry.value;
      }
    }
    return result;
  }

  /// Non-zero deltas for base-formula materials that the user has adjusted.
  /// Value is (current − base), positive or negative.
  Map<String, double> get baseAdjustments {
    final base = baseGrams;
    final result = <String, double>{};
    for (final m in base.keys) {
      final formulaVal = _session.formulaGrams[m];
      if (formulaVal == null) continue;
      final delta = formulaVal - base[m]!;
      if (delta.abs() > 0.0001) result[m] = delta;
    }
    return result;
  }

  /// Resets a base-formula material back to its original base amount.
  void resetBaseAdjustment(String material) {
    final base = baseGrams;
    if (base.containsKey(material)) {
      _session.formulaGrams[material] = base[material]!;
      notifyListeners();
    }
  }

  /// Simple gram-based percentages (material grams / total grams × 100).
  /// Each value sums to exactly 100%.
  Map<String, double> get normalizedPercentages {
    final total = totalGrams;
    if (total == 0) return {};
    return {
      for (final e in _session.formulaGrams.entries)
        e.key: (e.value / total) * 100,
    };
  }

  void setFormulaNormalized(Map<String, double> percentages) {
    _session.formulaPercentages = Map.from(percentages);
    notifyListeners();
  }

  void reset() {
    _session = SessionData();
    notifyListeners();
  }

  /// Restores local state from a previously saved Firestore session doc,
  /// so the participant can continue exactly where they left off.
  void restoreSession(Map<String, dynamic> data, String sessionId) {
    final materialCategories = (data['materialCategories']
            as Map<String, dynamic>? ??
        {})
        .map((k, v) => MapEntry(k, currentCategories(List<String>.from(v as List))));
    final materialRatings = (data['materialRatings'] as Map<String, dynamic>? ?? {})
        .map((k, v) => MapEntry(k, (v as num).toInt()));
    final accordAnswers = (data['accordAnswers'] as Map<String, dynamic>? ?? {})
        .map((k, v) => MapEntry(k, v as String));
    final colorAssociations =
        (data['colorAssociations'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, _parseColorInt(v)));

    _session = SessionData(
      participantName: data['participantName'] as String? ?? '',
      sessionId: sessionId,
      materialCategories: materialCategories,
      materialRatings: materialRatings,
      materialStars: materialRatings.map((k, v) => MapEntry(k, v > 0)),
      accordAnswers: accordAnswers,
      colorAssociations: colorAssociations,
      chosenBase: data['chosenBase'] as String? ?? '',
      perfumeName: data['perfumeName'] as String? ?? '',
    );

    final masterFormula = data['masterFormula'] as Map<String, dynamic>? ?? {};
    for (final e in masterFormula.entries) {
      _session.formulaGrams[e.key] = (e.value as num).toDouble();
    }

    notifyListeners();
  }
}

/// colorAssociations are stored as "#RRGGBB" strings — parse to an ARGB int.
int _parseColorInt(dynamic v) {
  final raw = v.toString();
  if (raw.startsWith('#')) {
    return int.parse('FF${raw.substring(1)}', radix: 16);
  }
  return int.tryParse(raw) ?? 0xFF808080;
}
