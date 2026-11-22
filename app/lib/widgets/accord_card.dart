import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'osmi_image.dart';

enum AccordCardState { idle, correct, wrong }

class AccordCard extends StatelessWidget {
  final String imageName;
  final String label;
  final AccordCardState state;
  final VoidCallback onTap;

  const AccordCard({
    super.key,
    required this.imageName,
    required this.label,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color borderColor = Colors.transparent;
    double borderWidth = 0;
    Widget? badge;

    switch (state) {
      case AccordCardState.correct:
        borderColor = AppColors.correctAnswer;
        borderWidth = 3;
        badge = _buildBadge(true);
      case AccordCardState.wrong:
        borderColor = AppColors.wrongAnswer;
        borderWidth = 3;
        badge = _buildBadge(false);
      case AccordCardState.idle:
        break;
    }

    return GestureDetector(
      onTap: state == AccordCardState.idle ? onTap : null,
      child: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 220,
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(14)),
                  child: OsmiImage(
                    assetPath: 'assets/images/accords/$imageName.png',
                    size: 180,
                    fallbackText: label,
                    circular: false,
                    fit: BoxFit.cover,
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.heading(18),
                  ),
                ),
              ],
            ),
          ),
          if (badge != null)
            Positioned(top: 12, right: 12, child: badge),
        ],
      ),
    );
  }

  Widget _buildBadge(bool correct) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color:
            correct ? AppColors.correctAnswer : AppColors.wrongAnswer,
        shape: BoxShape.circle,
      ),
      child: Icon(
        correct ? Icons.check : Icons.close,
        color: Colors.white,
        size: 20,
      ),
    );
  }
}
