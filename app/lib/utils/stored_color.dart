import 'package:flutter/material.dart';

import '../models/session_data.dart' show kColorMaterials;

/// Reads a colour as stored on a session document. Returns null if unreadable.
///
/// Accepted formats:
///  - "#RRGGBB" (current) or "RRGGBB"
///  - "#AARRGGBB" / "AARRGGBB" (alpha is ignored)
///  - a decimal ARGB integer, with or without a leading "#" (older app versions),
///    e.g. "4293306009" or "#4293306009"
///
/// Decimal values are only recognised at 9+ digits (a real ARGB value with full
/// alpha has 10), so a hex colour made only of digits, like "#808080", is read
/// as hex.
Color? parseStoredColor(Object? raw) {
  if (raw == null) return null;
  var s = raw.toString().trim();
  if (s.startsWith('#')) s = s.substring(1);
  if (RegExp(r'^\d{9,10}$').hasMatch(s)) {
    final n = int.parse(s) & 0xFFFFFF;
    return Color(0xFF000000 | n);
  }
  if (RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(s)) {
    return Color(0xFF000000 | (int.parse(s, radix: 16) & 0xFFFFFF));
  }
  if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(s)) {
    return Color(0xFF000000 | int.parse(s, radix: 16));
  }
  return null;
}

/// One entry to display in the colours row.
class ColorSlot {
  final String material;

  /// Null when the participant has no (readable) colour for this material.
  final Color? color;
  const ColorSlot(this.material, this.color);
}

/// The session's colours in a fixed order: the four [kColorMaterials] first, in
/// that order (an empty slot where one is missing), then any other materials
/// found in the data (older sessions) in the order stored, so nothing is hidden.
List<ColorSlot> orderedColorSlots(Map<String, dynamic> colors) {
  return [
    for (final m in kColorMaterials) ColorSlot(m, parseStoredColor(colors[m])),
    for (final e in colors.entries)
      if (!kColorMaterials.contains(e.key))
        ColorSlot(e.key, parseStoredColor(e.value)),
  ];
}
