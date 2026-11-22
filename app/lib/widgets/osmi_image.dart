import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Tries to load an asset image; falls back to a gold placeholder with text.
/// Set [blurred] to true to apply a gaussian blur — used before the participant
/// has categorised the material. The blur animates away when [blurred] becomes false.
class OsmiImage extends StatelessWidget {
  final String assetPath;
  final double size;
  final String fallbackText;
  final bool circular;
  final BoxFit fit;
  final bool blurred;

  const OsmiImage({
    super.key,
    required this.assetPath,
    required this.size,
    required this.fallbackText,
    this.circular = false,
    this.fit = BoxFit.cover,
    this.blurred = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = circular
        ? BorderRadius.circular(size / 2)
        : BorderRadius.circular(8);

    Widget image = ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          assetPath,
          key: UniqueKey(),
          width: size,
          height: size,
          fit: fit,
          gaplessPlayback: false,
          errorBuilder: (_, __, ___) => _buildFallback(),
        ),
      ),
    );

    if (blurred) {
      image = ClipRRect(
        borderRadius: radius,
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: image,
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: KeyedSubtree(
        key: ValueKey(blurred),
        child: image,
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.accent,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          fallbackText,
          textAlign: TextAlign.center,
          style: GoogleFonts.jost(
            fontSize: size > 80 ? 13 : 9,
            color: Colors.white,
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
