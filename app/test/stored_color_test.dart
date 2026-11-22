import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osmi_app/models/session_data.dart';
import 'package:osmi_app/utils/stored_color.dart';

void main() {
  const e6a699 = Color(0xFFE6A699);
  final decimal = 0xFFE6A699.toString(); // "4293306009", an old-format colour

  group('parseStoredColor', () {
    test('reads every stored format as the same colour', () {
      for (final v in [
        '#E6A699',
        'E6A699',
        'e6a699',
        '#FFE6A699',
        'FFE6A699',
        decimal,
        '#$decimal',
        ' #E6A699 ',
      ]) {
        expect(parseStoredColor(v), e6a699, reason: 'format "$v"');
      }
    });

    test('a hex colour made only of digits is read as hex, not as a decimal', () {
      expect(parseStoredColor('#808080'), const Color(0xFF808080));
      expect(parseStoredColor('#123456'), const Color(0xFF123456));
      expect(parseStoredColor('404040'), const Color(0xFF404040));
    });

    test('unreadable or missing values give null', () {
      for (final v in [null, '', '   ', 'zzzzzz', '#12', 'not a colour', '#1234567']) {
        expect(parseStoredColor(v), isNull, reason: '"$v"');
      }
    });
  });

  group('orderedColorSlots', () {
    final fixed = [...kColorMaterials];

    test('the four colour materials always come first, in the app order', () {
      expect(fixed,
          ['Bergamot EO', 'Ambroxan', 'Methyl Anthranilate', 'Gamma Octalactone']);
      // Firestore returns maps sorted by key, which is not the app order.
      final alphabetical = <String, dynamic>{
        'Ambroxan': '#111111',
        'Bergamot EO': '#222222',
        'Gamma Octalactone': '#333333',
        'Methyl Anthranilate': '#444444',
      };
      final slots = orderedColorSlots(alphabetical);
      expect(slots.map((s) => s.material).toList(), fixed);
      expect(slots.map((s) => s.color).toList(), const [
        Color(0xFF222222),
        Color(0xFF111111),
        Color(0xFF444444),
        Color(0xFF333333),
      ]);
    });

    test('a missing colour leaves an empty slot so the order stays fixed', () {
      final slots = orderedColorSlots({
        'Gamma Octalactone': '#333333',
        'Ambroxan': '#111111',
      });
      expect(slots.map((s) => s.material).toList(), fixed);
      expect(slots.map((s) => s.color).toList(),
          [null, const Color(0xFF111111), null, const Color(0xFF333333)]);
    });

    test('old colour entries are kept after the four, not hidden', () {
      final slots = orderedColorSlots({
        'Geosmin': '#0A0B0C',
        'Ambroxan': '#111111',
        'Hedione': decimal,
        'Allyl Hexanoate': '#010203',
      });
      expect(slots.map((s) => s.material).toList(),
          [...fixed, 'Geosmin', 'Hedione', 'Allyl Hexanoate']);
      expect(slots[4].color, const Color(0xFF0A0B0C));
      expect(slots[5].color, e6a699);
    });

    test('no colours at all gives four empty slots', () {
      final slots = orderedColorSlots({});
      expect(slots.map((s) => s.material).toList(), fixed);
      expect(slots.every((s) => s.color == null), isTrue);
    });
  });
}
