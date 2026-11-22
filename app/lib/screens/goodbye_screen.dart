import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/osmi_logo.dart';

class GoodbyeScreen extends StatefulWidget {
  final String participantName;
  final String perfumeName;

  const GoodbyeScreen({
    super.key,
    required this.participantName,
    required this.perfumeName,
  });

  @override
  State<GoodbyeScreen> createState() => _GoodbyeScreenState();
}

class _GoodbyeScreenState extends State<GoodbyeScreen>
    with SingleTickerProviderStateMixin {

  static const int _total = 14000; // total controller duration in ms

  late AnimationController _controller;

  // Fade + slide animations for all standard elements
  late Animation<double> _logoFade;
  late Animation<double> _logoSlide;
  late Animation<double> _lineTopFade;
  late Animation<double> _thankYouFade;
  late Animation<double> _thankYouSlide;
  late Animation<double> _italicFade;
  late Animation<double> _italicSlide;
  late Animation<double> _dividerFade;
  late Animation<double> _nameFade;
  late Animation<double> _nameSlide;
  late Animation<double> _byFade;
  late Animation<double> _bySlide;
  late Animation<double> _footerFade;

  // Closing line — separate fast-fade + slow scale for zoom-flash effect
  late Animation<double> _closingFade;
  late Animation<double> _closingScale;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _total),
    );

    // Helper: opacity fade over [delayMs, delayMs+durationMs]
    Animation<double> makeFade(int delayMs, int durationMs,
        {Curve curve = Curves.easeIn}) {
      final start = delayMs / _total;
      final end = ((delayMs + durationMs) / _total).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _controller,
        curve: Interval(start, end, curve: curve),
      );
    }

    // Helper: slide offset 0→1 (1 = fully visible / translated to 0)
    Animation<double> makeSlide(int delayMs, int durationMs) {
      final start = delayMs / _total;
      final end = ((delayMs + durationMs) / _total).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _controller,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      );
    }

    // ── Standard elements ───────────────────────────────────────────────
    _logoFade     = makeFade(0,     2400);
    _logoSlide    = makeSlide(0,    2400);

    _lineTopFade  = makeFade(1200,  1600);

    _thankYouFade = makeFade(2400,  2400);
    _thankYouSlide= makeSlide(2400, 2400);

    _italicFade   = makeFade(4000,  2400);
    _italicSlide  = makeSlide(4000, 2400);

    _dividerFade  = makeFade(5600,  1600);

    _nameFade     = makeFade(6800,  3200, curve: Curves.easeInOut);
    _nameSlide    = makeSlide(6800, 3200);

    _byFade       = makeFade(8000,  2400);
    _bySlide      = makeSlide(8000, 2400);

    _footerFade   = makeFade(11200, 1600);

    // ── Closing line — zoom-flash ────────────────────────────────────────
    // Opacity: flashes in fast (800ms) → text appears suddenly
    _closingFade = makeFade(9600, 800, curve: Curves.easeOut);
    // Scale: drifts from 1.7× → 1.0 slowly (2800ms) → settles into place
    _closingScale = Tween<double>(begin: 1.7, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Interval(
          9600 / _total,
          (9600 + 2800) / _total,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Standard cinematic reveal: fade + gentle upward slide
  Widget _reveal(
    Animation<double> fade,
    Animation<double> slide,
    Widget child,
  ) {
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: slide,
        builder: (_, c) => Transform.translate(
          offset: Offset(0, 24 * (1 - slide.value)),
          child: c,
        ),
        child: child,
      ),
    );
  }

  /// Simple fade only (for lines/dividers)
  Widget _justFade(Animation<double> fade, Widget child) =>
      FadeTransition(opacity: fade, child: child);

  /// Zoom-flash reveal for the closing line
  Widget _zoomFlash(Widget child) {
    return FadeTransition(
      opacity: _closingFade,
      child: ScaleTransition(
        scale: _closingScale,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName =
        widget.perfumeName.isEmpty ? 'My Perfume' : widget.perfumeName;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [

                  // ── Logo ──────────────────────────────────────────────
                  _reveal(
                    _logoFade,
                    _logoSlide,
                    OsmiLogo(size: 120, color: AppColors.primaryText),
                  ),
                  const SizedBox(height: 16),

                  // ── Gold line under logo ───────────────────────────
                  _justFade(
                    _lineTopFade,
                    Container(width: 60, height: 1, color: AppColors.accent),
                  ),
                  const SizedBox(height: 40),

                  // ── "Thank you for today." ─────────────────────────
                  _reveal(
                    _thankYouFade,
                    _thankYouSlide,
                    Text(
                      'Thank you for today.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 42,
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Italic poetic lines ────────────────────────────
                  _reveal(
                    _italicFade,
                    _italicSlide,
                    Column(
                      children: [
                        Text(
                          'You\'ve just created something that has\nnever existed before —',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 22,
                            color: AppColors.primaryText,
                            fontStyle: FontStyle.italic,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'a scent that is entirely yours.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 22,
                            color: AppColors.accent,
                            fontStyle: FontStyle.italic,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // ── Gold divider ───────────────────────────────────
                  _justFade(
                    _dividerFade,
                    Container(width: 80, height: 1, color: AppColors.accent),
                  ),
                  const SizedBox(height: 32),

                  // ── Perfume name ───────────────────────────────────
                  _reveal(
                    _nameFade,
                    _nameSlide,
                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 36,
                        color: AppColors.accent,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // ── "by [name]" ────────────────────────────────────
                  _reveal(
                    _byFade,
                    _bySlide,
                    Text(
                      'by ${widget.participantName}',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.jost(
                        fontSize: 16,
                        color: AppColors.neutral,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  const SizedBox(height: 48),

                  // ── Closing line — zoom-flash ──────────────────────
                  _zoomFlash(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Text(
                        'We hope scent will mean something\na little different to you from now on.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.jost(
                          fontSize: 15,
                          color: AppColors.neutral,
                          fontStyle: FontStyle.italic,
                          height: 1.8,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),

                  // ── Footer ─────────────────────────────────────────
                  _justFade(
                    _footerFade,
                    Text(
                      'OSMI LAB — ESSENCE & WORKSHOPS',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.jost(
                        fontSize: 11,
                        color: const Color(0xFFC8C8C8),
                        letterSpacing: 2,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),

                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
