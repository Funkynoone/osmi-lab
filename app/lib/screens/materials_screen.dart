import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/material_card.dart';
import '../widgets/osmi_button.dart';
import 'materials_results_screen.dart';

class MaterialsScreen extends StatelessWidget {
  const MaterialsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Consumer<SessionProvider>(
          builder: (ctx, provider, _) {
            final completed = _countCompleted(provider);
            final allDone = completed == kAllMaterials.length;

            return Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(40, 40, 40, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Materials',
                              style: AppTextStyles.heading(32)),
                          const SizedBox(height: 8),
                          Text(
                            '$completed / ${kAllMaterials.length} completed',
                            style: AppTextStyles.bodyMuted(14),
                          ),
                          const SizedBox(height: 4),
                          // Progress bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: completed / kAllMaterials.length,
                              backgroundColor:
                                  AppColors.neutral.withOpacity(0.2),
                              valueColor: const AlwaysStoppedAnimation(
                                  AppColors.accent),
                              minHeight: 3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Grid — 3 compact cards per row (landscape tablet)
                    Expanded(
                      child: GridView.builder(
                        padding:
                            const EdgeInsets.fromLTRB(24, 0, 24, 120),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 4.4,
                        ),
                        itemCount: kAllMaterials.length,
                        itemBuilder: (ctx, i) =>
                            MaterialCard(material: kAllMaterials[i]),
                      ),
                    ),
                  ],
                ),
                // Fixed bottom button
                if (allDone)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: _buildBottomBar(context),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  int _countCompleted(SessionProvider provider) {
    int count = 0;
    for (final m in kAllMaterials) {
      final cats = provider.session.materialCategories[m.name];
      final rating = provider.session.materialRatings[m.name];
      if ((cats != null && cats.isNotEmpty) || rating != null) count++;
    }
    return count;
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.background.withOpacity(0),
            AppColors.background,
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(40, 24, 40, 32),
      child: OsmiButton(
        label: 'See My Results',
        onPressed: () => Navigator.of(context)
            .pushReplacement(fadeRoute(const MaterialsResultsScreen())),
        style: OsmiButtonStyle.gold,
        width: double.infinity,
        fontSize: 16,
      ),
    );
  }
}
