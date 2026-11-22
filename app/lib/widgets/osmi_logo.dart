import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Static Osmi logo: a hand-drawn-style circle with "Osmi" centered inside.
/// Used on the welcome screen, goodbye screen, formula summary, etc.
/// The splash screen animates *building* this exact same visual.
class OsmiLogo extends StatelessWidget {
  final double size;
  final Color color;

  const OsmiLogo({
    super.key,
    this.size = 200,
    this.color = const Color(0xFF2C2C2C),
  });

  @override
  Widget build(BuildContext context) {
    final fontSize = (size * 0.175).clamp(12.0, 52.0);
    final letterSpacing = size * 0.035;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _CirclePainter(color),
          ),
          Text(
            'Osmi',
            style: GoogleFonts.cormorantGaramond(
              fontSize: fontSize,
              color: color,
              fontWeight: FontWeight.w400,
              letterSpacing: letterSpacing,
            ),
          ),
        ],
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  final Color color;
  const _CirclePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.007).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.415;

    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_CirclePainter old) => old.color != color;
}

/// Partial-arc painter used by the splash animation.
/// [progress] 0.0 → 1.0 draws the circle clockwise from the top.
class OsmiCircleArcPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  const OsmiCircleArcPainter({
    required this.progress,
    this.color = const Color(0xFF2C2C2C),
    this.strokeWidth = 1.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.415;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(OsmiCircleArcPainter old) =>
      old.progress != progress || old.color != color;
}
