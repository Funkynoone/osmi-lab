import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';
import '../widgets/formula_card.dart';
import '../widgets/osmi_button.dart';
import 'formula_builder_screen.dart';

class FormulaExplorerScreen extends StatefulWidget {
  const FormulaExplorerScreen({super.key});

  @override
  State<FormulaExplorerScreen> createState() => _FormulaExplorerScreenState();
}

class _FormulaExplorerScreenState extends State<FormulaExplorerScreen> {
  static const _id = '4160tuesdays';

  @override
  void initState() {
    super.initState();
    context.read<SessionProvider>().setChosenBase(_id);
  }

  void _startCreating() {
    final provider = context.read<SessionProvider>();
    provider.initBaseFormula();
    final sessionId = provider.session.sessionId;
    final chosenBase = provider.session.chosenBase;
    // Persist base choice to Firebase (fire-and-forget)
    SessionManager.saveChosenBase(
      sessionId: sessionId,
      chosenBase: chosenBase,
    );
    // Write base ingredients into masterFormula immediately
    SessionManager.writeBaseToMasterFormula(
      sessionId: sessionId,
      baseGrams: Map.from(k4160Base),
    );
    Navigator.of(context)
        .pushReplacement(fadeRoute(const FormulaBuilderScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(60, 48, 60, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Famous Formula',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.heading(32),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This perfume is built from materials you just smelled.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMuted(14),
                  ),
                ],
              ),
            ),
            // Single card
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 60),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: FormulaCard(
                      id: _id,
                      bottleImage: '4160sketch.png',
                      name: 'The Sexiest Scent On The Planet',
                      brand: '4160 Tuesdays',
                      perfumer: 'Sarah McCartney',
                      formula: k4160Base,
                      selected: true,
                      onChoose: () {},
                    ),
                  ),
                ),
              ),
            ),
            // Start creating button
            Padding(
              padding: const EdgeInsets.fromLTRB(60, 24, 60, 40),
              child: OsmiButton(
                label: 'Start Creating',
                onPressed: _startCreating,
                style: OsmiButtonStyle.gold,
                width: double.infinity,
                fontSize: 17,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
