import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osmi_app/models/session_data.dart';
import 'package:osmi_app/providers/session_provider.dart';
import 'package:osmi_app/theme/app_theme.dart';
import 'package:osmi_app/utils/email_template.dart';
import 'package:osmi_app/utils/reliable_writer.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

SessionProvider _provider() =>
    SessionProvider(writer: ReliableWriter(write: (docId, fields) async {}));

void main() {
  final names = kAllMaterials.map((m) => m.name).toList();

  group('material list', () {
    test('Eugenol and Dihydromyrcenol are gone; Heliotropex, Ethyl Maltol and '
        'Veramoss are in', () {
      expect(names, isNot(contains('Eugenol')));
      expect(names, isNot(contains('Dihydromyrcenol')));
      expect(names, containsAll(['Heliotropex', 'Ethyl Maltol', 'Veramoss']));
      expect(names.length, 20);
      expect(names, contains('Green Mandarin'));
      for (final gone in ['A-Iso Methyl Ionone', 'Stemone', 'Labdanum Abs']) {
        expect(names, isNot(contains(gone)));
      }
      expect(names.toSet().length, names.length, reason: 'no duplicates');
    });

    test('the four colour materials are unchanged and still come first', () {
      expect(kColorMaterials,
          ['Bergamot EO', 'Ambroxan', 'Methyl Anthranilate', 'Gamma Octalactone']);
      expect(names.take(4).toList(), kColorMaterials);
    });

    test('every material has an image file, a dilution and correct answers', () {
      for (final m in kAllMaterials) {
        expect(File('assets/images/materials/${m.imageName}.png').existsSync(),
            isTrue, reason: 'image for ${m.name}');
        expect(kCorrectAnswers.containsKey(m.name), isTrue,
            reason: 'answers for ${m.name}');
        expect(dilutionOf(m.name), greaterThan(0));
      }
    });

    test('the removed materials no longer have answers or images listed', () {
      for (final gone in ['Eugenol', 'Dihydromyrcenol']) {
        expect(kCorrectAnswers.containsKey(gone), isFalse);
        expect(kMaterialDilutions.containsKey(gone), isFalse);
      }
    });

    test('new material photos are registered (assets/images/materials/ is a '
        'declared asset directory) and sized for the app', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/images/materials/'));
      for (final f in ['heliotropex', 'ethylmaltol', 'veramoss', 'greenmandarin']) {
        final file = File('assets/images/materials/$f.png');
        expect(file.existsSync(), isTrue, reason: f);
        expect(file.lengthSync(), lessThan(300 * 1024), reason: '$f under 300 KB');
      }
    });
  });

  group('categories', () {
    test('Earthy exists, has a grey colour, and every category has a colour', () {
      expect(kCategories, contains('Earthy'));
      expect(kCategories.length, 11);
      expect(kCategories, contains('Creamy'));
      expect(kCategories, isNot(contains('Lactonic')));
      expect(kCategories, isNot(contains('Green')));
      expect(kCategoryColors.containsKey('Green'), isFalse);
      expect(kCategoryColors.containsKey('Lactonic'), isFalse);
      for (final c in kCategories) {
        expect(kCategoryColors.containsKey(c), isTrue, reason: 'colour for $c');
      }
      final grey = kCategoryColors['Earthy']!;
      // "Grey": channels are close together (low saturation).
      final channels = [grey.r, grey.g, grey.b];
      expect(channels.reduce((a, b) => a > b ? a : b) -
              channels.reduce((a, b) => a < b ? a : b),
          lessThan(0.08));
    });

    test('Earthy is readable as a pill: white text on it, and it as text on cream',
        () {
      final grey = kCategoryColors['Earthy']!;
      expect(_contrast(grey, Colors.white), greaterThanOrEqualTo(4.5));
      expect(_contrast(grey, AppColors.cream), greaterThanOrEqualTo(4.5));
    });

    test('the expected categories for the new materials and Patchouli', () {
      expect(kCorrectAnswers['Heliotropex'], unorderedEquals(['Floral', 'Creamy']));
      expect(kCorrectAnswers['Ethyl Maltol'], unorderedEquals(['Creamy', 'Spicy']));
      expect(kCorrectAnswers['Green Mandarin'], unorderedEquals(['Citrus', 'Fruity']));
      expect(kCorrectAnswers['Cassis Base 435B'], ['Fruity']);
      for (final gone in ['A-Iso Methyl Ionone', 'Stemone', 'Labdanum Abs']) {
        expect(kCorrectAnswers.containsKey(gone), isFalse);
      }
      expect(kCorrectAnswers['Veramoss'], ['Earthy']);
      expect(kCorrectAnswers['Patchouli EO'],
          unorderedEquals(['Woody', 'Spicy', 'Earthy']));
    });

    test('every correct-answer category is a real category', () {
      for (final e in kCorrectAnswers.entries) {
        for (final c in e.value) {
          expect(kCategories, contains(c), reason: '${e.key} -> $c');
        }
      }
    });
  });

  group('dilution', () {
    test('new materials use the 10% default with no special entries', () {
      for (final m in ['Heliotropex', 'Ethyl Maltol', 'Veramoss']) {
        expect(kMaterialDilutions.containsKey(m), isFalse);
        expect(dilutionOf(m), 0.10);
        expect(dilutionLabel(m), '10%');
      }
    });
  });

  group('old sessions: renamed and removed categories and materials', () {
    final legacy = <String, dynamic>{
      'participantName': 'Old Customer',
      'materialCategories': {
        'Coumarin': ['Lactonic'],
        'Stemone': ['Green', 'Lactonic', 'Fruity'],
        'Cassis Base 435B': ['Fruity', 'Green'],
      },
      'materialRatings': {'Stemone': 3, 'Labdanum Abs': 2, 'A-Iso Methyl Ionone': 1},
      'masterFormula': {
        'Bergamot EO': 2.1,
        'Cedramber': 2.1,
        'Labdanum Abs': 1.0,
        'Stemone': 1.0,
        'A-Iso Methyl Ionone': 0.5,
      },
    };

    test('saved "Lactonic" is read as "Creamy" and "Green" is dropped', () {
      final p = _provider()..restoreSession(legacy, 'old-1');
      final cats = p.session.materialCategories;
      expect(cats['Coumarin'], ['Creamy']);
      expect(cats['Stemone'], ['Creamy', 'Fruity']);
      expect(cats['Cassis Base 435B'], ['Fruity']);
      for (final list in cats.values) {
        expect(list, everyElement(isIn(kCategories)));
      }
    });

    test('ratings for removed materials are kept', () {
      final p = _provider()..restoreSession(legacy, 'old-1');
      expect(p.session.materialRatings['Stemone'], 3);
      expect(p.session.materialRatings['Labdanum Abs'], 2);
    });

    test('removed materials keep their ORIGINAL dilution, so old percentages do not change', () {
      expect(dilutionOf('Labdanum Abs'), 0.05);
      expect(dilutionOf('Stemone'), 0.01);
      expect(dilutionOf('A-Iso Methyl Ionone'), 0.10);
      final p = _provider()..restoreSession(legacy, 'old-1');
      final total = (2.1 + 2.1) * 0.10 + 1.0 * 0.05 + 1.0 * 0.01 + 0.5 * 0.10;
      expect(p.percentageOf('Labdanum Abs'), closeTo(1.0 * 0.05 / total * 100, 1e-9));
      expect(p.percentageOf('Stemone'), closeTo(1.0 * 0.01 / total * 100, 1e-9));
    });

    test('currentCategories translates, drops and de-duplicates', () {
      expect(currentCategories(['Lactonic', 'Creamy', 'Green', 'Citrus']), ['Creamy', 'Citrus']);
      expect(currentCategories([]), isEmpty);
    });
  });

  group('old sessions that contain the removed materials', () {
    // What a session saved before the swap looks like in Firestore.
    final legacy = <String, dynamic>{
      'participantName': 'Old Customer',
      'materialCategories': {
        'Eugenol': ['Spicy', 'Woody'],
        'Dihydromyrcenol': ['Citrus', 'Aquatic'],
        'Bergamot EO': ['Citrus'],
      },
      'materialRatings': {'Eugenol': 3, 'Dihydromyrcenol': 1, 'Bergamot EO': 2},
      'masterFormula': {
        'Bergamot EO': 2.1,
        'Cedramber': 2.1,
        'Eugenol': 0.4,
        'Dihydromyrcenol': 1.2,
      },
    };

    test('restoring one does not throw and keeps every rating', () {
      final p = _provider();
      expect(() => p.restoreSession(legacy, 'legacy-1'), returnsNormally);
      expect(p.session.materialRatings['Eugenol'], 3);
      expect(p.session.materialRatings['Dihydromyrcenol'], 1);
      expect(p.session.materialCategories['Eugenol'], ['Spicy', 'Woody']);
      expect(p.session.formulaGrams['Eugenol'], 0.4);
    });

    test('their formula still adds up, at the same 10% dilution as before', () {
      final p = _provider()..restoreSession(legacy, 'legacy-1');
      expect(dilutionLabel('Eugenol'), '10%');
      expect(dilutionLabel('Dihydromyrcenol'), '10%');
      final total = p.session.formulaGrams.keys
          .fold<double>(0, (s, m) => s + p.percentageOf(m));
      expect(total, closeTo(100, 1e-9));
      expect(p.percentageOf('Eugenol'),
          closeTo(0.4 * 0.1 / ((2.1 + 2.1 + 0.4 + 1.2) * 0.1) * 100, 1e-9));
    });

    test('the email template still renders their materials', () {
      final p = _provider()..restoreSession(legacy, 'legacy-1');
      final html = buildEmailHtml(
        participantName: 'Old Customer',
        perfumeName: 'Vintage',
        date: '1 May 2026',
        formulaGrams: p.session.formulaGrams,
        totalEffectiveGrams: p.totalEffectiveGrams,
        effectiveGramsOf: p.effectiveGrams,
        dilutionLabelOf: dilutionLabel,
      );
      expect(html, contains('Eugenol'));
      expect(html, contains('Dihydromyrcenol'));
    });

    test('unknown materials simply have no "correct answer" (the results grid '
        'reads them with a null-safe lookup)', () {
      expect(kCorrectAnswers['Eugenol'], isNull);
      expect(kCorrectAnswers['Eugenol'] ?? const <String>[], isEmpty);
    });
  });
}
