import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osmi_app/models/session_data.dart';

/// Materials taken out of the kit. Old sessions may still contain them, but they
/// must never be offered when adding a material.
const _retired = ['Eugenol', 'Dihydromyrcenol'];

List<File> _dartFilesUnderLib() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

String _norm(String path) => path.replaceAll('\\', '/');

void main() {
  test('no retired material is named anywhere in the app code', () {
    for (final f in _dartFilesUnderLib()) {
      final text = f.readAsStringSync();
      for (final name in _retired) {
        expect(text.contains(name), isFalse,
            reason: '$name found in ${_norm(f.path)}');
      }
    }
  });

  test('the "Add Material" list on the master tablet is built from kAllMaterials',
      () {
    final src = File('lib/screens/master/master_participant_screen.dart')
        .readAsStringSync();
    expect(src, contains('[...kAllMaterials]'));
    expect(src, contains('sortedMaterials.map'));
    // And that source has none of the retired materials.
    final names = kAllMaterials.map((m) => m.name).toList();
    expect(names, isNot(contains('Eugenol')));
    expect(names, isNot(contains('Dihydromyrcenol')));
    expect(names, containsAll(['Heliotropex', 'Ethyl Maltol', 'Veramoss']));
  });

  test('no screen or widget carries its own hard-coded list of materials', () {
    final materialNames = kAllMaterials.map((m) => m.name).toSet();
    for (final f in _dartFilesUnderLib()) {
      final path = _norm(f.path);
      if (path == 'lib/models/session_data.dart') continue; // the one source
      final text = f.readAsStringSync();
      final hits = materialNames.where((n) => text.contains("'$n'")).toList();
      // A picker list would name many materials. A couple of literals are
      // fine (e.g. the two materials pre-filled at 10%).
      expect(hits.length, lessThan(4),
          reason: '$path hard-codes ${hits.length} material names: $hits');
    }
  });

  test('the old category names are only mentioned in the old-session translator', () {
    for (final f in _dartFilesUnderLib()) {
      final path = _norm(f.path);
      if (path == 'lib/models/session_data.dart') continue;
      final text = f.readAsStringSync();
      expect(text.contains('Lactonic'), isFalse, reason: 'Lactonic in $path');
      expect(text.contains("'Green'"), isFalse, reason: "'Green' category in $path");
    }
  });

  test('no add-material list offers a retired material or category', () {
    final names = kAllMaterials.map((m) => m.name).toList();
    for (final gone in ['Eugenol', 'Dihydromyrcenol', 'A-Iso Methyl Ionone', 'Stemone', 'Labdanum Abs']) {
      expect(names, isNot(contains(gone)));
    }
  });

  test('the participant formula screen has no add-material picker', () {
    final src = File('lib/screens/formula_builder_screen.dart').readAsStringSync();
    expect(src.contains('kAllMaterials'), isFalse);
    expect(src.contains('Add Material'), isFalse);
  });
}
