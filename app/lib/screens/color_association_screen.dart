import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';
import 'materials_screen.dart';

class ColorAssociationScreen extends StatefulWidget {
  const ColorAssociationScreen({super.key});

  @override
  State<ColorAssociationScreen> createState() =>
      _ColorAssociationScreenState();
}

class _ColorAssociationScreenState extends State<ColorAssociationScreen> {
  int _currentIndex = 0;
  double _hue        = 30.0;
  double _saturation = 0.72;
  double _brightness = 0.82;

  /// Live background color — updated directly in setState on every
  /// drag event so the flood is instantaneous (no animation lag).
  Color _bgColor = AppColors.background;

  final Map<String, Color> _chosen = {};

  String get _currentMaterial => kColorMaterials[_currentIndex];
  bool get _isFirst           => _currentIndex == 0;
  bool get _isLast            => _currentIndex == kColorMaterials.length - 1;
  bool get _currentConfirmed  => _chosen.containsKey(_currentMaterial);

  Color get _selectedColor =>
      HSVColor.fromAHSV(1.0, _hue, _saturation, _brightness).toColor();

  Color _textColor(Color bg) =>
      bg.computeLuminance() > 0.35 ? const Color(0xFF2C2C2C) : Colors.white;

  // ── Picker handlers — update background live on every event ──────────────────

  void _onHueSatChanged(double hue, double saturation) {
    setState(() {
      _hue        = hue;
      _saturation = saturation;
      _bgColor    = HSVColor.fromAHSV(1.0, hue, saturation, _brightness).toColor();
    });
  }

  void _onBrightnessChanged(double brightness) {
    setState(() {
      _brightness = brightness;
      _bgColor    = HSVColor.fromAHSV(1.0, _hue, _saturation, brightness).toColor();
    });
  }

  // ── Navigation ────────────────────────────────────────────────────────────────

  void _confirmColor() {
    final color = _selectedColor;
    context.read<SessionProvider>().setColorAssociation(_currentMaterial, color);
    setState(() => _chosen[_currentMaterial] = color);
  }

  void _chooseColor() {
    _confirmColor();
    final color = _chosen[_currentMaterial]!;

    if (_isLast) {
      _saveAllToFirebase();
      setState(() {
        _currentIndex = kColorMaterials.length;
        _bgColor = AppColors.background;
      });
    } else {
      _doNavigateForward(fromColor: color);
    }
  }

  void _goBack() {
    if (_isFirst) return;
    setState(() {
      _currentIndex--;
      _restoreColorForCurrent();
      _bgColor = _chosen[_currentMaterial] ?? AppColors.background;
    });
  }

  void _goForward() {
    if (!_currentConfirmed || _isLast) return;
    _doNavigateForward(fromColor: _chosen[_currentMaterial]!);
  }

  void _doNavigateForward({required Color fromColor}) {
    setState(() {
      _currentIndex++;
      _restoreColorForCurrent();
      _bgColor = _chosen[_currentMaterial] ?? fromColor;
    });
  }

  void _restoreColorForCurrent() {
    final saved = _chosen[_currentMaterial];
    if (saved != null) {
      final hsv   = HSVColor.fromColor(saved);
      _hue        = hsv.hue;
      _saturation = hsv.saturation.clamp(0.0, 1.0);
      _brightness = hsv.value.clamp(0.0, 1.0);
    } else {
      _hue        = 30.0;
      _saturation = 0.72;
      _brightness = 0.82;
    }
  }

  void _saveAllToFirebase() {
    final provider  = context.read<SessionProvider>();
    final sessionId = provider.session.sessionId;
    SessionManager.saveColorAssociations(
      sessionId: sessionId,
      colors: Map.from(_chosen),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDone = _currentIndex >= kColorMaterials.length;
    final bg     = isDone ? AppColors.background : _bgColor;
    final textCol = _textColor(bg);

    return PopScope(
      canPop: false,
      child: Container(
        color: bg,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: isDone ? _buildSummary() : _buildPicker(textCol),
        ),
      ),
    );
  }

  // ── Picker layout ─────────────────────────────────────────────────────────────

  Widget _buildPicker(Color textCol) {
    final size       = MediaQuery.of(context).size;
    final circleDiam = (size.height * 0.46).clamp(200.0, 320.0);

    return SafeArea(
      child: Stack(
        children: [
          // ── Dot progress top-left ──────────────────────────────────────────
          Positioned(
            top: 20,
            left: 40,
            child: Row(
              children: List.generate(
                kColorMaterials.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.only(right: 8),
                  width: i == _currentIndex ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i < _currentIndex
                        ? textCol.withValues(alpha: 0.9)
                        : i == _currentIndex
                            ? textCol.withValues(alpha: 0.7)
                            : textCol.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),

          // ── Centered column: name + circle + brightness slider ─────────────
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Material name
                Text(
                  _currentMaterial,
                  style: GoogleFonts.cormorantGaramond(
                    fontSize: 38,
                    color: textCol,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 20),

                // Circular HSV picker
                _buildCirclePicker(circleDiam),

                const SizedBox(height: 22),

                // Horizontal brightness slider
                _HorizontalBrightnessSlider(
                  hue: _hue,
                  saturation: _saturation,
                  brightness: _brightness,
                  width: circleDiam,
                  onChanged: _onBrightnessChanged,
                  textCol: textCol,
                ),
              ],
            ),
          ),

          // ── Back / forward arrows — bottom-left ────────────────────────────
          Positioned(
            bottom: 32,
            left: 40,
            child: Row(
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _isFirst ? 0.0 : 1.0,
                  child: GestureDetector(
                    onTap: _isFirst ? null : _goBack,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: textCol.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: textCol.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(Icons.arrow_back, color: textCol, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (!_isLast)
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _currentConfirmed ? 1.0 : 0.35,
                    child: GestureDetector(
                      onTap: _currentConfirmed ? _goForward : null,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: textCol.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: textCol.withValues(alpha: 0.35),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(Icons.arrow_forward, color: textCol, size: 20),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ── Choose button — bottom-center ──────────────────────────────────
          Positioned(
            bottom: 32,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: _chooseColor,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 48, vertical: 16),
                  decoration: BoxDecoration(
                    color: textCol.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: textCol.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    _isLast ? 'Confirm & Continue' : 'Choose this color',
                    style: GoogleFonts.jost(
                      fontSize: 16,
                      color: textCol,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Circle picker widget ──────────────────────────────────────────────────────

  Widget _buildCirclePicker(double diam) {
    final radius = diam / 2;
    return SizedBox(
      width: diam,
      height: diam,
      child: GestureDetector(
        // onPanUpdate fires continuously during drag — live background update.
        onPanStart:  (d) => _handleCircleInput(d.localPosition, radius),
        onPanUpdate: (d) => _handleCircleInput(d.localPosition, radius),
        onTapDown:   (d) => _handleCircleInput(d.localPosition, radius),
        child: CustomPaint(
          painter: _HueSatPainter(
            hue:        _hue,
            saturation: _saturation,
            brightness: _brightness,
          ),
        ),
      ),
    );
  }

  void _handleCircleInput(Offset local, double radius) {
    final dx   = local.dx - radius;
    final dy   = local.dy - radius;
    final dist = math.sqrt(dx * dx + dy * dy);
    final sat  = (dist / radius).clamp(0.0, 1.0);
    var   hue  = math.atan2(dy, dx) * 180 / math.pi;
    if (hue < 0) hue += 360;
    _onHueSatChanged(hue, sat);
  }

  // ── Summary screen ────────────────────────────────────────────────────────────

  Widget _buildSummary() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your Color Palette', style: AppTextStyles.heading(32)),
            const SizedBox(height: 8),
            Text(
              'The colors your nose painted for each scent.',
              style: AppTextStyles.bodyMuted(14),
            ),
            const SizedBox(height: 48),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: kColorMaterials
                  .map((m) => _colorSwatch(m, _chosen[m] ?? AppColors.neutral))
                  .toList(),
            ),
            const SizedBox(height: 64),
            Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pushReplacement(
                    fadeRoute(const MaterialsScreen())),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 48, vertical: 16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryText,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Continue',
                    style: AppTextStyles.body(16,
                        color: AppColors.background,
                        weight: FontWeight.w500),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorSwatch(String material, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.neutral.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 100,
            child: Text(
              material,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(12),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── HSV Circle CustomPainter ─────────────────────────────────────────────────
//
// Layers (bottom → top):
//   1. SweepGradient — full hue spectrum at full saturation
//   2. RadialGradient — white at center → transparent at edge (reduces saturation)
//   3. Black overlay  — opacity = (1 − brightness) to darken
//   4. Indicator dot  — drawn outside clip so white border is never cropped

class _HueSatPainter extends CustomPainter {
  final double hue;
  final double saturation;
  final double brightness;

  _HueSatPainter({
    required this.hue,
    required this.saturation,
    required this.brightness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect   = Rect.fromCircle(center: center, radius: radius);

    // ── Clipped layers ─────────────────────────────────────────────────────────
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
            Color(0xFFFF0000), // 0°   red
            Color(0xFFFFFF00), // 60°  yellow
            Color(0xFF00FF00), // 120° green
            Color(0xFF00FFFF), // 180° cyan
            Color(0xFF0000FF), // 240° blue
            Color(0xFFFF00FF), // 300° magenta
            Color(0xFFFF0000), // 360° red again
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

    // 3. Black brightness overlay (none at brightness=1, full black at brightness=0)
    final blackAlpha = (1.0 - brightness).clamp(0.0, 1.0);
    if (blackAlpha > 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.black.withValues(alpha: blackAlpha),
      );
    }

    canvas.restore();

    // ── Indicator dot (drawn outside clip) ─────────────────────────────────────
    final hueRad    = hue * math.pi / 180;
    final dotCenter = Offset(
      center.dx + saturation * radius * math.cos(hueRad),
      center.dy + saturation * radius * math.sin(hueRad),
    );

    // Drop shadow
    canvas.drawCircle(
      dotCenter,
      14,
      Paint()
        ..color      = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    // White border
    canvas.drawCircle(dotCenter, 13, Paint()..color = Colors.white);
    // Colored fill
    canvas.drawCircle(
      dotCenter,
      10,
      Paint()
        ..color =
            HSVColor.fromAHSV(1.0, hue, saturation, brightness).toColor(),
    );
  }

  @override
  bool shouldRepaint(_HueSatPainter old) =>
      old.hue != hue ||
      old.saturation != saturation ||
      old.brightness != brightness;
}

// ─── Horizontal brightness slider ─────────────────────────────────────────────
//
// Left end = black, right end = current hue at full brightness.
// onChanged fires on every drag update for live background sync.

class _HorizontalBrightnessSlider extends StatelessWidget {
  final double hue;
  final double saturation;
  final double brightness;
  final double width;
  final ValueChanged<double> onChanged;
  final Color textCol;

  const _HorizontalBrightnessSlider({
    required this.hue,
    required this.saturation,
    required this.brightness,
    required this.width,
    required this.onChanged,
    required this.textCol,
  });

  static const double _trackH    = 26.0;
  static const double _thumbR    = 16.0;
  static const double _trackInset = _thumbR;

  double get _trackWidth => width - _trackInset * 2;

  @override
  Widget build(BuildContext context) {
    final fullColor  = HSVColor.fromAHSV(1.0, hue, saturation, 1.0).toColor();
    final thumbColor = HSVColor.fromAHSV(1.0, hue, saturation, brightness).toColor();
    final thumbLeft  = brightness * _trackWidth;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Labels
        SizedBox(
          width: width,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: _trackInset),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'DARK',
                  style: GoogleFonts.jost(
                    fontSize: 9,
                    color: textCol.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  'BRIGHT',
                  style: GoogleFonts.jost(
                    fontSize: 9,
                    color: textCol.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),

        // Track + thumb — outer SizedBox is 48dp tall for accessible touch target
        SizedBox(
          width: width,
          height: 48.0,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Track — GestureDetector covers full 48dp height
              Positioned(
                left: _trackInset,
                top: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) {
                    final x = d.localPosition.dx.clamp(0.0, _trackWidth);
                    onChanged(x / _trackWidth);
                  },
                  onTapDown: (d) {
                    final x = d.localPosition.dx.clamp(0.0, _trackWidth);
                    onChanged(x / _trackWidth);
                  },
                  child: SizedBox(
                    width: _trackWidth,
                    height: 48.0,
                    child: Center(
                      child: Container(
                        width: _trackWidth,
                        height: _trackH,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(_trackH / 2),
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end:   Alignment.centerRight,
                            colors: [
                              Colors.black,
                              Color.lerp(Colors.black, fullColor, 0.35)!,
                              Color.lerp(Colors.black, fullColor, 0.65)!,
                              fullColor,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Thumb — centred vertically in the 48dp stack
              Positioned(
                left: thumbLeft,
                top:  8.0,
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
                          color: thumbColor.withValues(alpha: 0.5),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
