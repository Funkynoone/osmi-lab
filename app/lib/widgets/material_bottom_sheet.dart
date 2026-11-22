import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';
import 'category_pill.dart';
import 'osmi_image.dart';
import 'osmi_button.dart';

class MaterialBottomSheet extends StatefulWidget {
  final MaterialData material;

  const MaterialBottomSheet({super.key, required this.material});

  @override
  State<MaterialBottomSheet> createState() => _MaterialBottomSheetState();
}

class _MaterialBottomSheetState extends State<MaterialBottomSheet> {
  late List<String> _selectedCategories;
  late int _rating; // 0–3
  late bool _blurred; // true until the customer presses Done for the first time

  // Color picking for the 4 kColorMaterials now happens on the full-screen
  // ColorPickScreen (lib/screens/color_pick_screen.dart) before this sheet
  // opens — the sheet only handles categories + rating.

  static const _goldStar = Color(0xFFC9963A);
  static const _greyStar = Color(0xFFBDB8AD);

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionProvider>().session;
    _selectedCategories = List.from(
      session.materialCategories[widget.material.name] ?? [],
    );
    _rating = session.materialRatings[widget.material.name] ?? 0;
    // Blurred if the customer has never pressed Done for this material before.
    _blurred = _selectedCategories.isEmpty;
  }

  void _toggleCategory(String cat) {
    setState(() {
      if (_selectedCategories.contains(cat)) {
        _selectedCategories.remove(cat);
      } else {
        _selectedCategories.add(cat);
      }
    });
  }

  void _tapStar(int tapped) {
    setState(() => _rating = (_rating == tapped) ? 0 : tapped);
  }

  void _done() {
    final provider = context.read<SessionProvider>();
    provider.setMaterialCategories(widget.material.name, _selectedCategories);
    provider.setMaterialRating(widget.material.name, _rating);

    // Incremental Firebase save so master sees updates in real time
    SessionManager.saveMaterialProgress(
      sessionId: provider.session.sessionId,
      material: widget.material.name,
      categories: _selectedCategories,
      rating: _rating,
    );

    Navigator.of(context).pop();
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Container(
      height: size.height * 0.85,
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // ── Handle ─────────────────────────────────────────────────────────
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 48,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.neutral.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // ── Body: categories + rating ──────────────────────────────────────
          Expanded(
            child: _buildCategoryStep(),
          ),
        ],
      ),
    );
  }

  // ─── Categories + rating (two-column layout) ─────────────────────────────────

  Widget _buildCategoryStep() {
    return Column(
      children: [
          // ── Two-column body ────────────────────────────────────────────────
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 20, 32, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── LEFT COLUMN (40%) ── name / image / stars ──────────────
                  Expanded(
                    flex: 4,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Material name — FittedBox shrinks long names
                          // (Phenyl Ethyl Alcohol) to fit one line instead of
                          // wrapping; the full name is always visible.
                          SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.material.name,
                                maxLines: 1,
                                softWrap: false,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.cormorantGaramond(
                                  fontSize: 32,
                                  color: AppColors.primaryText,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          OsmiImage(
                            assetPath:
                                'assets/images/materials/${widget.material.imageName}.png',
                            size: 160,
                            fallbackText: widget.material.name,
                            circular: true,
                            blurred: _blurred,
                          ),
                          const SizedBox(height: 20),

                          // Stars section label
                          Text(
                            'HOW MUCH DO YOU LIKE IT?',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.jost(
                              fontSize: 11,
                              color: AppColors.neutral,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // 3-star rating row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(3, (i) {
                              final starNum = i + 1;
                              final filled  = _rating >= starNum;
                              return GestureDetector(
                                onTap: () => _tapStar(starNum),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  child: Icon(
                                    filled
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    size: 44,
                                    color: filled ? _goldStar : _greyStar,
                                  ),
                                ),
                              );
                            }),
                          ),

                          // Rating label (Interesting / I like this / I love this)
                          if (_rating > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _ratingLabel(_rating),
                                style: GoogleFonts.cormorantGaramond(
                                  fontSize: 15,
                                  color: AppColors.accentAccessible,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 32),

                  // ── RIGHT COLUMN (60%) ── character category pills ──────────
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionLabel('Character'),
                            const SizedBox(height: 12),
                            // LayoutBuilder: equal-width pills with dynamic
                            // column count.  We prefer 3 columns but drop to
                            // 2 whenever the available space would make each
                            // pill narrower than 130 px — the safe minimum
                            // for "Aquatic" / "Leather" (longest labels) at 17 px.
                            LayoutBuilder(
                              builder: (context, constraints) {
                                const double hGap = 10.0;
                                const double minPillW = 130.0;

                                // Try 3 cols first; fall back to 2.
                                int cols = 3;
                                double pillW = (constraints.maxWidth -
                                        hGap * (cols - 1)) /
                                    cols;
                                if (pillW < minPillW) {
                                  cols = 2;
                                  pillW = (constraints.maxWidth -
                                          hGap * (cols - 1)) /
                                      cols;
                                }

                                return Wrap(
                                  spacing: hGap,
                                  runSpacing: 10,
                                  children: kCategories
                                      .map((cat) => SizedBox(
                                            width: pillW,
                                            child: CategoryPill(
                                              label: cat,
                                              selected: _selectedCategories
                                                  .contains(cat),
                                              onTap: () =>
                                                  _toggleCategory(cat),
                                            ),
                                          ))
                                      .toList(),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Done button — full width below both columns ────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
            child: OsmiButton(
              label: 'Done',
              onPressed: _selectedCategories.isNotEmpty ? _done : null,
              style: OsmiButtonStyle.filled,
              width: double.infinity,
            ),
          ),
      ],
    );
  }

  String _ratingLabel(int r) {
    switch (r) {
      case 1: return 'Interesting';
      case 2: return 'I like this';
      case 3: return 'I love this';
      default: return '';
    }
  }

  Widget _sectionLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.jost(
        fontSize: 11,
        color: AppColors.neutral,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.5,
      ),
    );
  }
}

