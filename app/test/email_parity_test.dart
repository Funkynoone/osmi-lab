import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osmi_app/models/session_data.dart';
import 'package:osmi_app/providers/session_provider.dart';
import 'package:osmi_app/utils/email_template.dart';
import 'package:osmi_app/utils/reliable_writer.dart';

/// Records what the Dart code produces for a fixed formula, so the Node tests
/// in apps_script/test can check the Apps Script port against it.
///
/// Run normally to verify the golden file still matches the Dart code.
/// Run with UPDATE_GOLDEN=1 to rewrite it after an intentional change.
const _goldenPath = 'apps_script/test/dart_golden.json';

const _participantName = 'Maya Jansen';
const _perfumeName = 'Golden Hour';
const _date = '12 April 2026';

// Distinct percentages (no ties), a half-way rounding case (0.125 g), 1% and 5%
// kit materials, and custom materials with the percentage in the name.
const _formula = <String, double>{
  'Bergamot EO': 2.1,
  'Cedramber': 2.07,
  'Iso E Super': 2.13,
  'Vanillin': 0.25,
  'Safraleine': 0.125,
  'Labdanum Abs': 0.4,
  'Ambroxan': 0.7,
  'Rose Abs 5%': 0.33,
  'A&B Absolute 7%': 0.2,
  'Oud 2,5%': 0.1,
  'Mystery Note': 0.05,
};

String _normalize(String html) =>
    html.replaceAll(RegExp(r'\s+'), ' ').replaceAll('> <', '><').trim();

Map<String, dynamic> _buildGolden() {
  // Same call the Summary screen made before email moved to the Apps Script.
  final provider =
      SessionProvider(writer: ReliableWriter(write: (docId, fields) async {}));
  for (final e in _formula.entries) {
    provider.setFormulaGrams(e.key, e.value);
  }

  final html = buildEmailHtml(
    participantName: _participantName,
    perfumeName: _perfumeName,
    date: _date,
    formulaGrams: provider.session.formulaGrams,
    totalEffectiveGrams: provider.totalEffectiveGrams,
    effectiveGramsOf: provider.effectiveGrams,
    dilutionLabelOf: dilutionLabel,
  );

  final exact = {
    for (final m in _formula.keys) m: provider.percentageOf(m),
  };
  final order = _formula.keys.toList()
    ..sort((a, b) => exact[b]!.compareTo(exact[a]!));

  return {
    'input': {
      'participantName': _participantName,
      'perfumeName': _perfumeName,
      'date': _date,
      'formula': _formula,
    },
    'subject': '✦ Osmi Lab — $_perfumeName ✦',
    'percentagesExact': exact,
    'dilutionLabels': {for (final m in _formula.keys) m: dilutionLabel(m)},
    'dilutions': {for (final m in _formula.keys) m: dilutionOf(m)},
    'rowOrder': order,
    'totalGrams': _formula.values.fold(0.0, (a, b) => a + b),
    'htmlNormalized': _normalize(html),
  };
}

void main() {
  test('sample formula has no percentage ties (sort order is unambiguous)', () {
    final golden = _buildGolden();
    final pcts = (golden['percentagesExact'] as Map).values.toSet();
    expect(pcts.length, _formula.length);
  });

  test('golden file matches what the Dart code produces', () {
    final golden = _buildGolden();
    final file = File(_goldenPath);

    if (Platform.environment['UPDATE_GOLDEN'] == '1') {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(golden)}\n');
      // ignore: avoid_print
      print('Wrote $_goldenPath');
      return;
    }

    expect(file.existsSync(), isTrue,
        reason: 'Run with UPDATE_GOLDEN=1 to create $_goldenPath');
    final saved = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(jsonDecode(jsonEncode(golden)), saved);
  });
}
