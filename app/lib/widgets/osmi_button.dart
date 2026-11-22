import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

enum OsmiButtonStyle { filled, outlined, gold }

class OsmiButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final OsmiButtonStyle style;
  final double? width;
  final double fontSize;
  /// Overrides the background colour (filled/gold styles only).
  final Color? overrideColor;
  /// Horizontal padding (default 32).
  final double paddingH;
  /// Vertical padding (default 16).
  final double paddingV;

  const OsmiButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = OsmiButtonStyle.filled,
    this.width,
    this.fontSize = 16,
    this.overrideColor,
    this.paddingH = 32,
    this.paddingV = 16,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null;

    Color bg;
    Color fg;
    Color border;

    switch (style) {
      case OsmiButtonStyle.filled:
        bg = overrideColor ??
            (isDisabled ? AppColors.neutral : AppColors.primaryText);
        fg = AppColors.background;
        border = Colors.transparent;
      case OsmiButtonStyle.outlined:
        bg = Colors.transparent;
        fg = AppColors.primaryText;
        border = AppColors.primaryText;
      case OsmiButtonStyle.gold:
        bg = overrideColor ??
            (isDisabled ? AppColors.neutral : AppColors.accent);
        fg = AppColors.primaryText;
        border = Colors.transparent;
    }

    Widget button = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: paddingH,
              vertical: paddingV,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border, width: 1.5),
            ),
            child: Center(
              child: Text(
                label,
                style: GoogleFonts.jost(
                  fontSize: fontSize,
                  color: fg,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return button;
  }
}
