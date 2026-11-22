import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';

/// Full-screen immersive color picker for the 4 kColorMaterials.
/// The whole background IS the selected color — true and unmodified —
/// so the participant associates the smell with a precise color.
/// Pops with `true` when the color is confirmed.
class ColorPickScreen extends StatefulWidget {
  final MaterialData material;

  const ColorPickScreen({super.key, required this.material});

  @override
  State<ColorPickScreen> createState() => _ColorPickScreenState();
}

class _ColorPickScreenState extends State<ColorPickScreen> {
  // Neutral mid-tone default so adaptive contrast has a sane starting point.
  double _hue        = 30.0;
  double _saturation = 0.45;
  double _brightness = 0.70;

  Color get _selectedColor =>
      HSVColor.fromAHSV(1.0, _hue, _saturation, _brightness).toColor();

  /// Adaptive foreground: dark on light backgrounds, light on dark ones.
  Color get _fg => _selectedColor.computeLuminance() > 0.5
      ? const Color(0xFF2C2C2C)
      : Colors.white;

  @override
  void initState() {
    super.initState();
    // Pre-populate with previously saved color if it exists.
    final saved = context
        .read<SessionProvider>()
        .session
        .getColor(widget.material.name);
    if (saved != null) {
      final hsv   = HSVColor.fromColor(saved);
      _hue        = hsv.hue;
      _saturation = hsv.saturation.clamp(0.0, 1.0);
      _brightness = hsv.value.clamp(0.0, 1.0);
    }
  }

  void _confirm() {
    final provider = context.read<SessionProvider>();
    provider.setColorAssociation(widget.material.name, _selectedColor);

    // saveColorAssociations overwrites the whole Firestore field, so push
    // the full map (same structure as before: { material: ARGB_int_string }).
    final allColors = <String, Color>{
      for (final e in provider.session.colorAssociations.entries)
        e.key: Color(e.value),
    };
    SessionManager.saveColorAssociations(
      sessionId: provider.session.sessionId,
      colors: allColors,
    );

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wheelDiam = (size.height * 0.5).clamp(220.0, 340.0);
    final fg = _fg;

    return Scaffold(
      // AnimatedContainer smooths the flood (~250ms); resting state is
      // exactly the selected color — no overlay, tint, or darkening.
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        color: _selectedColor,
        child: SafeArea(
          child: Stack(
            children: [
              // ── Material name + instruction, top-center ────────────────
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 60),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.material.name,
                          maxLines: 1,
                          style: AppTextStyles.heading(36).copyWith(color: fg),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'WHAT COLOR DOES IT REMIND YOU OF?',
                      style: GoogleFonts.jost(
                        fontSize: 11,
                        color: fg.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w500,
                        letterSpacing: 1.8,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Wheel centered, slider to its right ────────────────────
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildWheel(wheelDiam, fg),
                    const SizedBox(width: 44),
                    _VerticalBrightnessSlider(
                      hue: _hue,
                      saturation: _saturation,
                      brightness: _brightness,
                      height: wheelDiam,
                      fg: fg,
                      onChanged: (b) => setState(() => _brightness = b),
                    ),
                  ],
                ),
              ),

              // ── Confirm button, bottom-center ──────────────────────────
              Positioned(
                bottom: 32,
                left: 0,
                right: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: _confirm,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 48, vertical: 16),
                      decoration: BoxDecoration(
                        color: fg.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: fg.withValues(alpha: 0.6),
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        'Choose this color',
                        style: GoogleFonts.jost(
                          fontSize: 16,
                          color: fg,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWheel(double diam, Color fg) {
    final radius = diam / 2;
    return Container(
      // Hairline adaptive outline so the wheel stays visible when the
      // background is close to colors inside it.
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: fg.withValues(alpha: 0.55), width: 1),
      ),
      child: SizedBox(
        width: diam,
        height: diam,
        child: GestureDetector(
          onPanStart:  (d) => _handleWheelInput(d.localPosition, radius),
          onPanUpdate: (d) => _handleWheelInput(d.localPosition, radius),
          onTapDown:   (d) => _handleWheelInput(d.localPosition, radius),
          child: CustomPaint(
            painter: _HueSatWheelPainter(
              hue:        _hue,
              saturation: _saturation,
              brightness: _brightness,
            ),
          ),
        ),
      ),
    );
  }

  void _handleWheelInput(Offset local, double radius) {
    final dx   = local.dx - radius;
    final dy   = local.dy - radius;
    final dist = math.sqrt(dx * dx + dy * dy);
    final sat  = (dist / radius).clamp(0.0, 1.0);
    var   hue  = math.atan2(dy, dx) * 180 / math.pi;
    if (hue < 0) hue += 360;
    setState(() {
      _hue        = hue;
      _saturation = sat;
    });
  }
}

// ─── HSV hue/saturation wheel painter ─────────────────────────────────────────

class _HueSatWheelPainter extends CustomPainter {
  final double hue;
  final double saturation;
  final double brightness;

  _HueSatWheelPainter({
    required this.hue,
    required this.saturation,
    required this.brightness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect   = Rect.fromCircle(center: center, radius: radius);

    canvas.save();
    canvas.clipPath(Path()..addOval(rect));

    // 1. Hue sweep
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          colors: const [
            Color(0xFFFF0000),
            Color(0xFFFFFF00),
            Color(0xFF00FF00),
            Color(0xFF00FFFF),
            Color(0xFF0000FF),
            Color(0xFFFF00FF),
            Color(0xFFFF0000),
          ],
        ).createShader(rect),
    );

    // 2. White radial overlay → desaturates toward center
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white,
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );

    // 3. Black brightness overlay
    final blackAlpha = (1.0 - brightness).clamp(0.0, 1.0);
    if (blackAlpha > 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.black.withValues(alpha: blackAlpha),
      );
    }

    canvas.restore();

    // Indicator dot (drawn outside clip)
    final hueRad    = hue * math.pi / 180;
    final dotCenter = Offset(
      center.dx + saturation * radius * math.cos(hueRad),
      center.dy + saturation * radius * math.sin(hueRad),
    );
    canvas.drawCircle(
      dotCenter,
      13,
      Paint()
        ..color      = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(dotCenter, 12, Paint()..color = Colors.white);
    canvas.drawCircle(
      dotCenter,
      9,
      Paint()
        ..color =
            HSVColor.fromAHSV(1.0, hue, saturation, brightness).toColor(),
    );
  }

  @override
  bool shouldRepaint(_HueSatWheelPainter old) =>
      old.hue != hue ||
      old.saturation != saturation ||
      old.brightness != brightness;
}

// ─── Vertical brightness slider (adaptive) ────────────────────────────────────
// Top = bright (current hue at full value), bottom = black.

class _VerticalBrightnessSlider extends StatelessWidget {
  final double hue;
  final double saturation;
  final double brightness;
  final double height;
  final Color fg;
  final ValueChanged<double> onChanged;

  const _VerticalBrightnessSlider({
    required this.hue,
    required this.saturation,
    required this.brightness,
    required this.height,
    required this.fg,
    required this.onChanged,
  });

  static const double _trackW   = 26.0;
  static const double _thumbR   = 16.0;
  static const double _inset    = _thumbR;
  static const double _hitWidth = 48.0;

  double get _trackHeight => height - _inset * 2;

  @override
  Widget build(BuildContext context) {
    final fullColor  = HSVColor.fromAHSV(1.0, hue, saturation, 1.0).toColor();
    final thumbColor =
        HSVColor.fromAHSV(1.0, hue, saturation, brightness).toColor();
    final thumbTop = (1.0 - brightness) * _trackHeight;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'BRIGHT',
          style: GoogleFonts.jost(
            fontSize: 9,
            color: fg.withValues(alpha: 0.7),
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: _hitWidth,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: _inset,
                left: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (d) {
                    final y = d.localPosition.dy.clamp(0.0, _trackHeight);
                    onChanged(1.0 - y / _trackHeight);
                  },
                  onTapDown: (d) {
                    final y = d.localPosition.dy.clamp(0.0, _trackHeight);
                    onChanged(1.0 - y / _trackHeight);
                  },
                  child: SizedBox(
                    width: _hitWidth,
                    height: _trackHeight,
                    child: Center(
                      child: Container(
                        width: _trackW,
                        height: _trackHeight,
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(_trackW / 2),
                          // Hairline adaptive outline for visibility
                          border: Border.all(
                            color: fg.withValues(alpha: 0.55),
                            width: 1,
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end:   Alignment.bottomCenter,
                            colors: [
                              fullColor,
                              Color.lerp(Colors.black, fullColor, 0.65)!,
                              Color.lerp(Colors.black, fullColor, 0.35)!,
                              Colors.black,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Thumb
              Positioned(
                top: thumbTop,
                left: _hitWidth / 2 - _thumbR,
                child: IgnorePointer(
                  child: Container(
                    width:  _thumbR * 2,
                    height: _thumbR * 2,
                    decoration: BoxDecoration(
                      shape:  BoxShape.circle,
                      color:  thumbColor,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'DARK',
          style: GoogleFonts.jost(
            fontSize: 9,
            color: fg.withValues(alpha: 0.7),
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}
