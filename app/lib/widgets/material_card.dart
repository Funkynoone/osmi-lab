import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../screens/color_pick_screen.dart';
import '../theme/app_theme.dart';
import 'osmi_image.dart';
import 'material_bottom_sheet.dart';

class MaterialCard extends StatelessWidget {
  final MaterialData material;

  const MaterialCard({super.key, required this.material});

  @override
  Widget build(BuildContext context) {
    return Consumer<SessionProvider>(
      builder: (ctx, provider, _) {
        final categories =
            provider.session.materialCategories[material.name] ?? [];
        final isDone = categories.isNotEmpty;
        final rating = provider.session.materialRatings[material.name] ?? 0;
        final isStarred = rating > 0;

        // For the 4 color materials: once a color is chosen, it becomes the
        // card background, with adaptive contrast for all foreground elements
        // (same luminance logic as the full-screen color picker).
        final chosenColor = kColorMaterials.contains(material.name)
            ? provider.session.getColor(material.name)
            : null;
        final hasColor = chosenColor != null;
        final fg = hasColor
            ? (chosenColor.computeLuminance() > 0.5
                ? const Color(0xFF2C2C2C)
                : Colors.white)
            : AppColors.primaryText;

        return GestureDetector(
          onTap: () => _openSheet(ctx),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: hasColor
                  ? chosenColor
                  : isDone
                      ? const Color(0xFFEDF5ED)
                      : AppColors.secondaryBackground,
              borderRadius: BorderRadius.circular(13),
              border: isStarred
                  ? Border.all(
                      color: hasColor
                          ? fg.withValues(alpha: 0.8)
                          : const Color(0xFFD4AF37),
                      width: 1.5,
                    )
                  : null,
              boxShadow: isStarred
                  ? [
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.7),
                        blurRadius: 6,
                        spreadRadius: 0,
                        offset: Offset.zero,
                      ),
                      BoxShadow(
                        color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                        blurRadius: 12,
                        spreadRadius: -2,
                        offset: Offset.zero,
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: const Color(0xFFC9963A).withValues(alpha: 0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 5,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Row(
              children: [
                OsmiImage(
                  assetPath:
                      'assets/images/materials/${material.imageName}.png',
                  size: 46,
                  fallbackText: material.name,
                  circular: true,
                  blurred: !isDone,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // FittedBox scales long names (e.g. Phenyl Ethyl Alcohol)
                      // down slightly instead of wrapping to a second line.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          material.name,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTextStyles.heading(14)
                              .copyWith(color: fg),
                        ),
                      ),
                      if (categories.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 3,
                          runSpacing: 2,
                          clipBehavior: Clip.hardEdge,
                          children: categories
                              .map((c) => _miniPill(c,
                                  adaptiveFg: hasColor ? fg : null))
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // 3-star rating display
                if (rating > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (i) => Icon(
                      (i + 1) <= rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 13,
                      color: hasColor ? fg : const Color(0xFFC9963A),
                    )),
                  ),
                if (isDone && rating == 0)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: hasColor ? fg : AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right,
                  color: hasColor
                      ? fg.withValues(alpha: 0.7)
                      : AppColors.neutral,
                  size: 14,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _miniPill(String label, {Color? adaptiveFg}) {
    // On a colored card, pills use the adaptive foreground so they stay
    // legible on any chosen background color.
    if (adaptiveFg != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: adaptiveFg.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: adaptiveFg.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.body(9, color: adaptiveFg),
        ),
      );
    }
    if (label == 'Creamy') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F2E8),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFFC9963A), width: 1.0),
        ),
        child: Text(
          label,
          style: AppTextStyles.body(9, color: const Color(0xFF8B6B2A)),
        ),
      );
    }
    final catColor = kCategoryColors[label] ?? AppColors.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: catColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: AppTextStyles.body(9, color: catColor),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    // The 4 color materials get the full-screen immersive color page first;
    // once the color is confirmed, the categories + rating sheet opens.
    if (kColorMaterials.contains(material.name)) {
      final confirmed = await Navigator.of(context).push<bool>(
        fadeRoute(ColorPickScreen(material: material)),
      );
      if (confirmed != true || !context.mounted) return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<SessionProvider>(),
        child: MaterialBottomSheet(material: material),
      ),
    );
  }
}
