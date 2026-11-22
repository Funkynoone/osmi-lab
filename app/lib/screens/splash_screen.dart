import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/osmi_logo.dart';
import 'welcome_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // Total: 5000 ms
  // 0.00 → 0.30  (0–1500ms)  : circle draws clockwise
  // 0.30 → 0.36  (1500–1800) : O fades in
  // 0.36 → 0.42  (1800–2100) : s fades in
  // 0.42 → 0.48  (2100–2400) : m fades in
  // 0.48 → 0.54  (2400–2700) : i fades in
  // 0.54 → 0.70  (2700–3500) : hold
  // 0.70 → 0.84  (3500–4200) : subtitle fades in
  // 0.84 → 1.00  (4200–5000) : screen fades out → navigate
  static const int _total = 5000;
  static const double _logoSize = 240.0;
  static const Color _ink = Color(0xFF2C2C2C);

  late AnimationController _controller;

  late Animation<double> _circleDraw;
  late Animation<double> _fadeO;
  late Animation<double> _fadeS;
  late Animation<double> _fadeM;
  late Animation<double> _fadeI;
  late Animation<double> _subtitleFade;
  late Animation<double> _screenFadeOut;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _total),
    );

    Animation<double> iv(
      double start,
      double end, {
      Curve curve = Curves.easeIn,
    }) =>
        CurvedAnimation(
          parent: _controller,
          curve: Interval(start, end, curve: curve),
        );

    _circleDraw   = iv(0.00, 0.30, curve: Curves.easeInOut);
    _fadeO        = iv(0.30, 0.36);
    _fadeS        = iv(0.36, 0.42);
    _fadeM        = iv(0.42, 0.48);
    _fadeI        = iv(0.48, 0.54);
    _subtitleFade = iv(0.70, 0.84, curve: Curves.easeIn);
    _screenFadeOut = iv(0.84, 1.00, curve: Curves.easeOut);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const WelcomeScreen(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 800),
          ),
        );
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F0E8),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final screenOpacity =
              (1.0 - _screenFadeOut.value).clamp(0.0, 1.0);

          return Opacity(
            opacity: screenOpacity,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // ── Circle + letters ────────────────────────────────
                  SizedBox(
                    width: _logoSize,
                    height: _logoSize,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(_logoSize, _logoSize),
                          painter: OsmiCircleArcPainter(
                            progress: _circleDraw.value,
                            color: _ink,
                            strokeWidth: _logoSize * 0.007,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _letter('O', _fadeO),
                            _letter('s', _fadeS),
                            _letter('m', _fadeM),
                            _letter('i', _fadeI),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Subtitle ────────────────────────────────────────
                  Opacity(
                    opacity: _subtitleFade.value,
                    child: Text(
                      'Essence & Workshops',
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 17,
                        color: _ink.withValues(alpha: 0.6),
                        letterSpacing: 3.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _letter(String char, Animation<double> fade) {
    return FadeTransition(
      opacity: fade,
      child: Text(
        char,
        style: GoogleFonts.cormorantGaramond(
          fontSize: (_logoSize * 0.175).clamp(12.0, 52.0),
          color: _ink,
          fontWeight: FontWeight.w400,
          letterSpacing: _logoSize * 0.035,
        ),
      ),
    );
  }
}
