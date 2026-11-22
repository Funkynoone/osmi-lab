import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const Map<String, Color> kCategoryColors = {
  'Citrus':   Color(0xFFE8C547),
  'Floral':   Color(0xFFE8A0B4),
  'Fruity':   Color(0xFFC0392B),
  'Aquatic':  Color(0xFF7BA8C9),
  'Woody':    Color(0xFFA0876B),
  'Spicy':    Color(0xFFC9623A),
  'Musky':    Color(0xFFBFAE8E),
  'Smoky':    Color(0xFF7A7A7A),
  'Creamy':   Color(0xFFD4AA70),
  'Leather':  Color(0xFF4A2C18),
  // Warm stone grey: 5.6:1 with white text and 5.2:1 as text on cream, so it
  // passes AA in both pill states (Smoky, the other grey, is neutral and lighter).
  'Earthy':   Color(0xFF6E675F),
};

class AppColors {
  static const Color background = Color(0xFFF5F0E8);
  static const Color primaryText = Color(0xFF2C2C2C);
  static const Color accent = Color(0xFFC9963A);
  // Darker gold — passes WCAG AA on all cream/white app backgrounds
  static const Color accentAccessible = Color(0xFF8B6520);
  static const Color secondaryBackground = Color(0xFFEDE8DC);
  static const Color correctAnswer = Color(0xFF3D7A3D);
  static const Color wrongAnswer = Color(0xFF9B3A3A);
  static const Color missedAnswer = Color(0xFF8FA88F);
  static const Color neutral = Color(0xFF8A7F6E);
  static const Color cream = Color(0xFFFAF6EE);
}

class AppTextStyles {
  static TextStyle heading(double size, {Color? color}) =>
      GoogleFonts.cormorantGaramond(
        fontSize: size,
        color: color ?? AppColors.primaryText,
        fontWeight: FontWeight.w600,
      );

  static TextStyle headingGold(double size) =>
      GoogleFonts.cormorantGaramond(
        fontSize: size,
        color: AppColors.accentAccessible,
        fontWeight: FontWeight.w600,
      );

  static TextStyle body(double size, {Color? color, FontWeight? weight}) =>
      GoogleFonts.jost(
        fontSize: size,
        color: color ?? AppColors.primaryText,
        fontWeight: weight ?? FontWeight.w400,
      );

  static TextStyle bodyMuted(double size) => GoogleFonts.jost(
        fontSize: size,
        color: AppColors.neutral,
      );

  static TextStyle bodyItalic(double size, {Color? color}) =>
      GoogleFonts.jost(
        fontSize: size,
        color: color ?? AppColors.neutral,
        fontStyle: FontStyle.italic,
      );

  static TextStyle label(double size) => GoogleFonts.jost(
        fontSize: size,
        color: AppColors.neutral,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.2,
      );
}

class AppDecorations {
  static BoxDecoration card({Color? color, bool elevated = true}) =>
      BoxDecoration(
        color: color ?? AppColors.secondaryBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: const Color(0xFFC9963A).withOpacity(0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : [],
      );
}

PageRoute<T> fadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
    transitionDuration: const Duration(milliseconds: 400),
  );
}

PageRoute<T> slideRoute<T>(Widget page, {bool fromRight = true}) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) {
      final begin = Offset(fromRight ? 1.0 : -1.0, 0.0);
      const end = Offset.zero;
      final tween =
          Tween(begin: begin, end: end).chain(CurveTween(curve: Curves.easeOut));
      return SlideTransition(position: animation.drive(tween), child: child);
    },
    transitionDuration: const Duration(milliseconds: 350),
  );
}
