import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final src = File('assets/images/osmi_logo.png');
  final original = img.decodeImage(src.readAsBytesSync())!;

  // 22% transparent padding on each side → logo uses ~56% of icon canvas
  final padPct = 0.22;
  final padPx = (original.width * padPct).round();
  final newSize = original.width + padPx * 2;

  final padded = img.Image(width: newSize, height: newSize);
  img.fill(padded, color: img.ColorRgba8(0, 0, 0, 0)); // transparent bg
  img.compositeImage(padded, original, dstX: padPx, dstY: padPx);

  src.writeAsBytesSync(img.encodePng(padded));
  print(
    'Done — original: ${original.width}×${original.height} '
    '→ padded: ${newSize}×${newSize} (${padPx}px padding per side)',
  );
}
