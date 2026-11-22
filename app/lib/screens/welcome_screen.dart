import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';
import '../widgets/master_pin_dialog.dart';
import '../widgets/osmi_button.dart';
import '../widgets/osmi_logo.dart';
import 'accords_screen.dart';
import 'formula_builder_screen.dart';
import 'formula_explorer_screen.dart';
import 'formula_name_screen.dart';
import 'materials_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  final _nameController = TextEditingController();
  bool _canBegin = false;
  bool _registering = false;
  Timer? _lpTimer;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() {
      final valid = _nameController.text.trim().length >= 2;
      if (valid != _canBegin) setState(() => _canBegin = valid);
    });
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
  }

  @override
  void dispose() {
    _lpTimer?.cancel();
    _nameController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _showMasterPinDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => const MasterPinDialog(),
    );
  }

  Future<void> _begin() async {
    final name = _nameController.text.trim();
    if (name.length < 2) return;
    setState(() => _registering = true);

    final existing =
        await SessionManager.findResumableSession(participantName: name);

    if (existing != null && mounted) {
      setState(() => _registering = false);
      final resume = await _showResumeDialog(name);
      if (resume == true) {
        if (!mounted) return;
        final provider = context.read<SessionProvider>();
        provider.restoreSession(existing, existing['id'] as String);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          fadeRoute(_resumeTargetScreen(existing)),
        );
        return;
      }
      setState(() => _registering = true);
    }

    if (!mounted) return;
    final provider = context.read<SessionProvider>();
    provider.setName(name);

    // Never enter the flow without a real session id. The exception carries the
    // id that was used so Retry reuses the same document (no duplicates).
    String? retryId;
    String sessionId;
    while (true) {
      try {
        sessionId = await SessionManager.registerParticipant(
          participantName: name,
          retryId: retryId,
        );
        break;
      } on SessionRegistrationException catch (e) {
        retryId = e.docId;
        if (!mounted) return;
        setState(() => _registering = false);
        final retry = await _showConnectionDialog();
        if (retry != true || !mounted) return;
        setState(() => _registering = true);
      }
    }
    provider.setSessionId(sessionId);

    if (!mounted) return;
    setState(() => _registering = false);
    // "Connect colors and smells" intro removed — go straight to materials.
    Navigator.of(context).pushReplacement(
      fadeRoute(const MaterialsScreen()),
    );
  }

  /// Mirrors the stage-inference logic used on the master tablet
  /// (master_home_screen.dart) to send the participant back to where
  /// they left off.
  Widget _resumeTargetScreen(Map<String, dynamic> data) {
    if (data['masterFinished'] == true) {
      return const FormulaNameScreen();
    }
    final masterFormula = data['masterFormula'] as Map? ?? {};
    if (masterFormula.isNotEmpty) {
      return const FormulaBuilderScreen();
    }
    final chosenBase = data['chosenBase'] as String? ?? '';
    if (chosenBase.isNotEmpty) {
      return const FormulaExplorerScreen();
    }
    final accordAnswers = data['accordAnswers'] as Map? ?? {};
    final materialCategories = data['materialCategories'] as Map? ?? {};
    if (accordAnswers.isNotEmpty ||
        materialCategories.length >= kAllMaterials.length) {
      return const AccordsScreen();
    }
    return const MaterialsScreen();
  }

  Future<bool?> _showConnectionDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text(
          'Could not connect. Check the wifi and try again.',
          style: GoogleFonts.jost(
            fontSize: 15,
            color: AppColors.primaryText.withValues(alpha: 0.85),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.jost(fontSize: 14, color: AppColors.neutral),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Retry',
              style: GoogleFonts.jost(
                fontSize: 14,
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showResumeDialog(String name) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Welcome back, $name',
          style: GoogleFonts.cormorantGaramond(
            fontSize: 22,
            color: AppColors.primaryText,
            fontWeight: FontWeight.w500,
          ),
        ),
        content: Text(
          'Do you want to continue your session?',
          style: GoogleFonts.jost(
            fontSize: 14,
            color: AppColors.primaryText.withValues(alpha: 0.8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Start fresh',
              style: GoogleFonts.jost(fontSize: 14, color: AppColors.neutral),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Continue',
              style: GoogleFonts.jost(
                fontSize: 14,
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: FadeTransition(
          opacity: _fadeAnim,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo
                  _buildLogo(),
                  const SizedBox(height: 20),
                  // Subtitle
                  Text(
                    'Essence & Workshops',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 18,
                      color: AppColors.primaryText,
                      letterSpacing: 3,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 60),
                  // Name field
                  _buildNameField(),
                  const SizedBox(height: 40),
                  // Begin button
                  _registering
                      ? const SizedBox(
                          height: 48,
                          width: 240,
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        )
                      : OsmiButton(
                          label: 'Begin',
                          onPressed: _canBegin ? _begin : null,
                          style: OsmiButtonStyle.filled,
                          width: 240,
                          fontSize: 17,
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        _lpTimer = Timer(const Duration(milliseconds: 1500), () {
          if (mounted) _showMasterPinDialog();
        });
      },
      onPointerUp: (_) => _lpTimer?.cancel(),
      onPointerCancel: (_) => _lpTimer?.cancel(),
      child: OsmiLogo(size: 220, color: AppColors.primaryText),
    );
  }

  Widget _buildNameField() {
    return SizedBox(
      width: 320,
      child: TextField(
        controller: _nameController,
        textAlign: TextAlign.center,
        style: GoogleFonts.jost(
          fontSize: 18,
          color: AppColors.primaryText,
        ),
        cursorColor: AppColors.accent,
        decoration: InputDecoration(
          hintText: 'Your name',
          hintStyle: GoogleFonts.jost(
            fontSize: 18,
            color: AppColors.neutral,
          ),
          enabledBorder: UnderlineInputBorder(
            borderSide: BorderSide(
              color: AppColors.neutral.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(
              color: AppColors.accent,
              width: 1.5,
            ),
          ),
        ),
        onSubmitted: (_) => _begin(),
      ),
    );
  }
}
