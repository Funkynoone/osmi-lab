import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'osmi_image.dart';

class FormulaCard extends StatelessWidget {
  final String id;
  final String bottleImage;
  final String name;
  final String brand;
  final String perfumer;
  final Map<String, double> formula;
  final bool selected;
  final VoidCallback onChoose;

  const FormulaCard({
    super.key,
    required this.id,
    required this.bottleImage,
    required this.name,
    required this.brand,
    required this.perfumer,
    required this.formula,
    required this.selected,
    required this.onChoose,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? AppColors.accent : Colors.transparent,
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: selected
                ? AppColors.accent.withOpacity(0.2)
                : Colors.black.withOpacity(0.06),
            blurRadius: selected ? 20 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bottleSize = (constraints.maxHeight - 48) * 0.5;
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                OsmiImage(
                  assetPath: 'assets/images/formulas/$bottleImage',
                  size: bottleSize,
                  fallbackText: name,
                  circular: false,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 16),
                Text(name, style: AppTextStyles.heading(22)),
                const SizedBox(height: 4),
                Text(brand, style: AppTextStyles.bodyItalic(13)),
                const SizedBox(height: 2),
                Text('Perfumer · $perfumer', style: AppTextStyles.bodyMuted(12)),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: formula.entries
                      .map((e) => _pill(e.key))
                      .toList(),
                ),
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: onChoose,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 28, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? AppColors.accent
                            : AppColors.primaryText,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      selected ? 'Selected' : 'Choose this base',
                      style: AppTextStyles.body(14,
                          color: AppColors.primaryText),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _pill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.accent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(label, style: AppTextStyles.body(12, color: AppColors.accent)),
    );
  }
}
