import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/osmi_button.dart';
import '../widgets/save_checkpoint.dart';
import 'accords_screen.dart';

class MaterialsResultsScreen extends StatefulWidget {
  const MaterialsResultsScreen({super.key});

  @override
  State<MaterialsResultsScreen> createState() =>
      _MaterialsResultsScreenState();
}

class _MaterialsResultsScreenState extends State<MaterialsResultsScreen> {
  bool _peeking = false;
  final _hScrollController = ScrollController();

  // Hint overlay state
  double _hintOpacity = 0.0;
  bool _hintDismissed = false;

  static const _bgSage  = Color(0xFFDDE8DD);
  static const _bgCream = Color(0xFFF5F0E8);

  @override
  void initState() {
    super.initState();
    // Fade in the hint on first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _hintOpacity = 1.0);
    });
  }

  @override
  void dispose() {
    _hScrollController.dispose();
    super.dispose();
  }

  bool _leaving = false;

  Future<void> _continue() async {
    if (_leaving) return;
    _leaving = true;
    await ensureSessionSaved(context);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(fadeRoute(const AccordsScreen()));
  }

  void _dismissHint() {
    if (!_hintDismissed && _hintOpacity > 0.0) {
      setState(() => _hintOpacity = 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          color: _peeking ? _bgCream : _bgSage,
          child: SafeArea(
            child: Stack(
              children: [
                // ── Main content ──────────────────────────────────────────
                Column(
                  children: [
                    // ── Everything above the button is inside the GestureDetector ──
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onLongPressStart: (_) =>
                            setState(() => _peeking = true),
                        onLongPressEnd: (_) =>
                            setState(() => _peeking = false),
                        child: Column(
                          children: [
                            // Sticky category-name header
                            _StickyHeader(
                              hScrollController: _hScrollController,
                              peeking: _peeking,
                            ),
                            // Scrollable material rows
                            Expanded(
                              child: _DataGrid(
                                peeking: _peeking,
                                session: session,
                                hScrollController: _hScrollController,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Continue button — bottom right, compact ───────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 8, 32, 20),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OsmiButton(
                          label: 'Continue →',
                          onPressed: _continue,
                          style: OsmiButtonStyle.filled,
                          fontSize: 14,
                          overrideColor: const Color(0xFFC9963A),
                          paddingH: 32,
                          paddingV: 16,
                        ),
                      ),
                    ),
                  ],
                ),

                // ── Hint overlay ──────────────────────────────────────────
                if (!_hintDismissed)
                  AnimatedOpacity(
                    opacity: _hintOpacity,
                    duration: Duration(
                      milliseconds: _hintOpacity > 0.0 ? 400 : 300,
                    ),
                    onEnd: () {
                      if (_hintOpacity == 0.0 && mounted) {
                        setState(() => _hintDismissed = true);
                      }
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _dismissHint,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                        child: Container(
                          color: Colors.transparent,
                          alignment: Alignment.center,
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 40),
                            child: Text(
                              'Press and hold to reveal the correct answers',
                              style: GoogleFonts.cormorantGaramond(
                                fontSize: 22,
                                color: const Color(0xFF2C2C2C),
                                fontStyle: FontStyle.italic,
                              ),
                              textAlign: TextAlign.center,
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
      ),
    );
  }
}

// ─── Sticky category-name header ──────────────────────────────────────────────

class _StickyHeader extends StatelessWidget {
  final ScrollController hScrollController;
  final bool peeking;

  const _StickyHeader({
    required this.hScrollController,
    required this.peeking,
  });

  static const _rowHeaderWidth = 158.0;
  static const _colWidth = 70.0;
  static const _headerHeight = 90.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: peeking
                ? AppColors.neutral.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
      ),
      child: SingleChildScrollView(
        controller: hScrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(left: 40),
        child: Row(
          children: [
            const SizedBox(width: _rowHeaderWidth),
            ...kCategories.map((cat) {
              final catColor = kCategoryColors[cat] ?? AppColors.neutral;
              return SizedBox(
                width: _colWidth,
                height: _headerHeight,
                child: Center(
                  child: Transform.rotate(
                    angle: -0.785, // -45°
                    child: Text(
                      cat,
                      style: AppTextStyles.body(
                        10,
                        color: peeking
                            ? catColor
                            : catColor.withValues(alpha: 0.85),
                        weight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ─── Scrollable material × category grid ─────────────────────────────────────

class _DataGrid extends StatefulWidget {
  final bool peeking;
  final SessionData session;
  final ScrollController hScrollController;

  const _DataGrid({
    required this.peeking,
    required this.session,
    required this.hScrollController,
  });

  @override
  State<_DataGrid> createState() => _DataGridState();
}

class _DataGridState extends State<_DataGrid> {
  late final ScrollController _hScroll;

  static const _rowHeaderWidth = 158.0;
  static const _colWidth = 70.0;
  static const _rowHeight = 42.0;

  @override
  void initState() {
    super.initState();
    _hScroll = ScrollController();
    _hScroll.addListener(() {
      if (widget.hScrollController.hasClients) {
        widget.hScrollController.jumpTo(_hScroll.offset);
      }
    });
  }

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        controller: _hScroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(left: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: kAllMaterials.map((material) {
            // Which categories to show depends on mode
            final activeCats = widget.peeking
                ? (kCorrectAnswers[material.name] ?? [])
                : (widget.session.materialCategories[material.name] ?? []);

            // When peeking, find which correct answers the customer also chose
            // — these dots get the pulsing glow effect.
            final customerCats =
                widget.session.materialCategories[material.name] ?? [];
            final correctCats = kCorrectAnswers[material.name] ?? [];
            final matchedCats = widget.peeking
                ? Set<String>.from(
                    correctCats.where((c) => customerCats.contains(c)))
                : <String>{};

            final isStarred =
                widget.session.materialStars[material.name] ?? false;
            final isEven =
                kAllMaterials.indexOf(material).isEven;

            final rowBg = isEven
                ? Colors.transparent
                : (widget.peeking
                    ? AppColors.secondaryBackground.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.08));

            return Container(
              color: rowBg,
              child: Row(
                children: [
                  // Material name
                  SizedBox(
                    width: _rowHeaderWidth,
                    height: _rowHeight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                material.name,
                                style: AppTextStyles.body(
                                  11,
                                  color: widget.peeking
                                      ? AppColors.primaryText
                                      : AppColors.primaryText
                                          .withValues(alpha: 0.8),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isStarred) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.star_rounded,
                                size: 11,
                                color: Color(0xFFD4AF37),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Category dot columns
                  ...kCategories.map((cat) {
                    final hasCategory = activeCats.contains(cat);
                    final isMatched = matchedCats.contains(cat);
                    return SizedBox(
                      width: _colWidth,
                      height: _rowHeight,
                      child: Center(
                        child: hasCategory
                            ? _dot(cat, matched: isMatched)
                            : const SizedBox.shrink(),
                      ),
                    );
                  }),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _dot(String cat, {bool matched = false}) {
    if (cat == 'Creamy') {
      if (matched) {
        return const _GlowDot(
          color: Color(0xFFC9963A),
          creamy: true,
        );
      }
      return Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: const Color(0xFFF8F2E8),
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFFC9963A),
            width: 1.5,
          ),
        ),
      );
    }
    final catColor = kCategoryColors[cat] ?? AppColors.accent;
    if (matched) return _GlowDot(color: catColor);
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: catColor,
        shape: BoxShape.circle,
      ),
    );
  }
}

// ─── Pulsing glow dot — shown for correctly-matched categories on peek ────────

class _GlowDot extends StatefulWidget {
  final Color color;
  final bool creamy;

  const _GlowDot({required this.color, this.creamy = false});

  @override
  State<_GlowDot> createState() => _GlowDotState();
}

class _GlowDotState extends State<_GlowDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    )..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final t = _anim.value;
        // Scale: 1.0 → 1.45 — noticeable but contained within grid cell
        final scale = 1.0 + t * 0.45;
        // Glow: faint → intense
        final glowAlpha = 0.45 + t * 0.55;
        final blurRadius = 6.0 + t * 12.0;
        final spreadRadius = 1.0 + t * 4.0;

        final glowColor = widget.creamy
            ? const Color(0xFFC9963A) // gold glow for creamy
            : widget.color;

        return Transform.scale(
          scale: scale,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: widget.creamy
                  ? const Color(0xFFF8F2E8)
                  : widget.color,
              shape: BoxShape.circle,
              border: widget.creamy
                  ? Border.all(color: const Color(0xFFC9963A), width: 1.5)
                  : null,
              boxShadow: [
                BoxShadow(
                  color: glowColor.withValues(alpha: glowAlpha),
                  blurRadius: blurRadius,
                  spreadRadius: spreadRadius,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
