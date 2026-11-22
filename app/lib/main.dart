import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'providers/session_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/welcome_screen.dart';
import 'screens/materials_screen.dart';
import 'screens/materials_results_screen.dart';
import 'screens/accords_screen.dart';
// Color association folded into material_bottom_sheet.dart — screen kept for reference.
// import 'screens/color_association_screen.dart';
import 'screens/formula_explorer_screen.dart';
import 'screens/formula_builder_screen.dart';
// "Connect colors and smells" intro removed from flow — file kept for reference.
// import 'screens/scent_transition_screen.dart';
import 'screens/formula_name_screen.dart';
import 'screens/formula_summary_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/save_indicator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase init error (non-fatal): $e');
  }
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  PaintingBinding.instance.imageCache.clear();
  PaintingBinding.instance.imageCache.clearLiveImages();
  runApp(const OsmiApp());
}

class OsmiApp extends StatelessWidget {
  const OsmiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SessionProvider(),
      child: MaterialApp(
        title: 'Osmi',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.accent,
          ).copyWith(
            surface: AppColors.background,
          ),
          scaffoldBackgroundColor: AppColors.background,
          useMaterial3: true,
        ),
        builder: (context, child) => Stack(
          children: [
            child!,
            Positioned(
              bottom: 14,
              right: 20,
              child: Text(
                'osmi.lab',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 13,
                  color: AppColors.primaryText.withValues(alpha: 0.25),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                ),
              ),
            ),
            const Positioned(
              bottom: 14,
              left: 20,
              child: IgnorePointer(child: SaveIndicator()),
            ),
          ],
        ),
        home: const SplashScreen(),
        onGenerateRoute: (settings) {
          Widget page;
          switch (settings.name) {
            case '/welcome':
              page = const WelcomeScreen();
            case '/materials':
              page = const MaterialsScreen();
            case '/materials-results':
              page = const MaterialsResultsScreen();
            case '/accords':
              page = const AccordsScreen();
            // '/scent-transition' route removed — intro screen no longer in flow.
            // '/color-association' route removed — color picking now happens
            // inside the material bottom sheet for the 4 kColorMaterials.
            case '/formula-explorer':
              page = const FormulaExplorerScreen();
            case '/formula-builder':
              page = const FormulaBuilderScreen();
            case '/formula-name':
              page = const FormulaNameScreen();
            case '/formula-summary':
              page = const FormulaSummaryScreen();
            default:
              page = const WelcomeScreen();
          }
          return fadeRoute(page);
        },
      ),
    );
  }
}
