import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class CategoryPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const CategoryPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  // Creamy special colours
  static const _creamyBorder    = Color(0xFFC9963A); // gold — both states
  static const _creamyFillUnsel = Color(0xFFF8F2E8); // milky white
  static const _creamyFillSel   = Color(0xFFE8D9C0); // warm tan
  static const _creamyTextUnsel = Color(0xFF6B4E1A); // darker warm brown — passes WCAG AA
  static const _creamyTextSel   = Color(0xFF2C2C2C); // charcoal

  // Categories whose color fails WCAG AA contrast on cream/white — use charcoal text instead
  static const _needsDarkText = {'Citrus', 'Floral', 'Aquatic', 'Musky'};

  @override
  Widget build(BuildContext context) {
    final catColor  = kCategoryColors[label] ?? AppColors.accent;
    final isCreamy = label == 'Creamy';

    final fillColor   = isCreamy
        ? (selected ? _creamyFillSel : _creamyFillUnsel)
        : (selected ? catColor : AppColors.cream);
    final borderColor = isCreamy ? _creamyBorder : catColor;
    final textColor   = isCreamy
        ? (selected ? _creamyTextSel : _creamyTextUnsel)
        : _needsDarkText.contains(label)
            ? const Color(0xFF2C2C2C)          // charcoal passes on all fills
            : (selected ? Colors.white : catColor);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: borderColor,
            width: isCreamy ? 1.5 : 1.2,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.jost(
            fontSize: 17,
            color: textColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
