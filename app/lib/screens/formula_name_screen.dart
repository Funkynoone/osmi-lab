import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';
import '../widgets/save_checkpoint.dart';
import 'formula_summary_screen.dart';

class FormulaNameScreen extends StatefulWidget {
  const FormulaNameScreen({super.key});

  @override
  State<FormulaNameScreen> createState() => _FormulaNameScreenState();
}

class _FormulaNameScreenState extends State<FormulaNameScreen>
    with SingleTickerProviderStateMixin {
  final _nameController = TextEditingController();
  bool _canReveal = false;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() {
      final valid = _nameController.text.trim().length >= 2;
      if (valid != _canReveal) setState(() => _canReveal = valid);
    });
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeIn);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  bool _leaving = false;

  Future<void> _reveal() async {
    if (_leaving) return;
    final name = _nameController.text.trim();
    if (name.length < 2) return;
    _leaving = true;
    final provider = context.read<SessionProvider>();
    provider.setPerfumeName(name);
    // Persist the chosen perfume name; the checkpoint below waits for it (and
    // anything still queued from earlier screens) before moving on.
    SessionManager.savePerfumeName(
      sessionId: provider.session.sessionId,
      perfumeName: name,
    );
    await ensureSessionSaved(context);
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(fadeRoute(const FormulaSummaryScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final participantName =
        context.read<SessionProvider>().session.participantName;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: FadeTransition(
          opacity: _fadeAnim,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Bottle illustration
                  Image.asset(
                    'assets/images/formulas/bottleplaceholder.png',
                    height: 320,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 48),
                  Text(
                    'NAME YOUR PERFUME',
                    style: GoogleFonts.jost(
                      fontSize: 11,
                      color: AppColors.neutral,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: 380,
                    child: TextField(
                      controller: _nameController,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 32,
                        color: AppColors.accent,
                        fontWeight: FontWeight.w600,
                      ),
                      cursorColor: AppColors.accent,
                      decoration: InputDecoration(
                        hintText: 'Give it a name…',
                        hintStyle: GoogleFonts.cormorantGaramond(
                          fontSize: 28,
                          color: AppColors.accent.withValues(alpha: 0.35),
                          fontWeight: FontWeight.w400,
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.accent.withValues(alpha: 0.4),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.accent,
                            width: 2,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _reveal(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'by $participantName',
                    style: AppTextStyles.bodyItalic(15),
                  ),
                  const SizedBox(height: 48),
                  GestureDetector(
                    onTap: _canReveal ? _reveal : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 48, vertical: 16),
                      decoration: BoxDecoration(
                        color: _canReveal
                            ? AppColors.accent
                            : AppColors.neutral.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Reveal My Formula',
                        style: AppTextStyles.body(
                          16,
                          color: _canReveal
                              ? AppColors.primaryText
                              : AppColors.neutral,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
