import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/osmi_image.dart';
import 'materials_screen.dart';

class ScentTransitionScreen extends StatefulWidget {
  const ScentTransitionScreen({super.key});

  @override
  State<ScentTransitionScreen> createState() => _ScentTransitionScreenState();
}

class _ScentTransitionScreenState extends State<ScentTransitionScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..forward();
    _fadeAnim =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeIn);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F0E8),
        body: SafeArea(
          child: Column(
            children: [
              // Logo top
              Padding(
                padding: const EdgeInsets.only(top: 36),
                child: OsmiImage(
                  assetPath: 'assets/images/logo.png',
                  size: 56,
                  fallbackText: 'OSMI',
                  circular: true,
                ),
              ),
              // Centered text block
              Expanded(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 80),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Now we will connect the senses.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 28,
                              color: AppColors.primaryText,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Smell each material and let your instinct guide you — what color does it remind you of?',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.jost(
                              fontSize: 16,
                              color: AppColors.neutral,
                              fontWeight: FontWeight.w400,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Continue button
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 0, 40, 48),
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pushReplacement(
                      fadeRoute(const MaterialsScreen())),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 48, vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Continue',
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 20,
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
