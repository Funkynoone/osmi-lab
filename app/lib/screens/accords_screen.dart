import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/accord_card.dart';
import '../widgets/osmi_button.dart';
import '../widgets/save_checkpoint.dart';
import '../utils/session_manager.dart';
import 'formula_explorer_screen.dart';
import 'materials_results_screen.dart';

class AccordsScreen extends StatefulWidget {
  const AccordsScreen({super.key});

  @override
  State<AccordsScreen> createState() => _AccordsScreenState();
}

class _AccordsScreenState extends State<AccordsScreen> {
  int _currentIndex = 0;
  bool _revealed = false;
  String? _selectedImageName;

  /// All confirmed answers so far — accord name → chosen image name.
  /// Retained across forward navigation to restore previously-answered accords.
  final Map<String, String> _answers = {};

  // Staggered card visibility for the reveal animation
  final List<bool> _cardVisible = [false, false, false];

  AccordData get _current => kAccords[_currentIndex];

  bool get _isCorrect =>
      _selectedImageName != null &&
      _selectedImageName == _current.correctImageName;

  // ── Reveal ────────────────────────────────────────────────────────────────────

  void _reveal() {
    setState(() {
      _revealed = true;
      _cardVisible[0] = false;
      _cardVisible[1] = false;
      _cardVisible[2] = false;
    });
    for (int i = 0; i < _cardVisible.length; i++) {
      Future.delayed(Duration(milliseconds: 150 * (i + 1)), () {
        if (mounted) setState(() => _cardVisible[i] = true);
      });
    }
  }

  // ── Select an answer ──────────────────────────────────────────────────────────
  // Guard: only selectable when no answer has been chosen yet.

  void _selectOption(String imageName) {
    if (_selectedImageName != null) return;
    final accord = _current;
    setState(() => _selectedImageName = imageName);
    _answers[accord.name] = imageName;

    final provider = context.read<SessionProvider>();
    provider.setAccordAnswer(accord.name, imageName);
    SessionManager.saveAccordAnswer(
      sessionId: provider.session.sessionId,
      accord: accord.name,
      answer: imageName,
    );
  }

  // ── Try again ─────────────────────────────────────────────────────────────────
  // Resets the current accord locally — participant picks again.

  void _tryAgain() {
    setState(() {
      _answers.remove(_current.name);
      _selectedImageName = null;
    });
  }

  // ── Navigation ────────────────────────────────────────────────────────────────

  void _advance() {
    if (!mounted) return;
    if (_currentIndex < kAccords.length - 1) {
      setState(() {
        _currentIndex++;
        final prevAnswer = _answers[_current.name];
        _selectedImageName = prevAnswer;
        if (prevAnswer != null) {
          _revealed = true;
          for (int i = 0; i < _cardVisible.length; i++) _cardVisible[i] = true;
        } else {
          _revealed = false;
          for (int i = 0; i < _cardVisible.length; i++) _cardVisible[i] = false;
        }
      });
    } else {
      _leaveToExplorer();
    }
  }

  bool _leaving = false;

  Future<void> _leaveToExplorer() async {
    if (_leaving) return;
    _leaving = true;
    await ensureSessionSaved(context);
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(fadeRoute(const FormulaExplorerScreen()));
  }

  /// Back arrow — on the first accord this leaves the accords flow entirely
  /// and returns to materials_results_screen.dart (answers already saved
  /// remain untouched). On later accords it steps back one accord.
  void _handleBack() {
    if (_currentIndex == 0) {
      Navigator.of(context)
          .pushReplacement(fadeRoute(const MaterialsResultsScreen()));
      return;
    }
    _goBack();
  }

  /// Go back — accord always resets to selectable state so the answer can be
  /// changed freely (previousl answer is not restored visually).
  void _goBack() {
    if (_currentIndex == 0) return;
    setState(() {
      _currentIndex--;
      _selectedImageName = null; // reset to selectable — do NOT restore answer
      _revealed = true;
      for (int i = 0; i < _cardVisible.length; i++) _cardVisible[i] = true;
    });
  }

  // ── Card state ────────────────────────────────────────────────────────────────

  AccordCardState _cardState(String imageName) {
    if (_selectedImageName == null) return AccordCardState.idle;
    if (imageName == _current.correctImageName) return AccordCardState.correct;
    if (imageName == _selectedImageName) return AccordCardState.wrong;
    return AccordCardState.idle;
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final showTryAgain =
        _revealed && _selectedImageName != null && !_isCorrect;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            // ── Main content ───────────────────────────────────────────────────
            Column(
              children: [
                // Top bar: back arrow + dot progress
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 32, 40, 0),
                  child: Row(
                    children: [
                      IconButton(
                        iconSize: 24,
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(
                            minWidth: 48, minHeight: 48),
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Color(0xFF2C2C2C),
                        ),
                        onPressed: _handleBack,
                      ),
                      const SizedBox(width: 4),
                      ...List.generate(
                        kAccords.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(right: 8),
                          width: i == _currentIndex ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i <= _currentIndex
                                ? AppColors.accent
                                : AppColors.neutral.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: _revealed
                        ? _buildRevealedPhase()
                        : _buildBlindPhase(),
                  ),
                ),
              ],
            ),

            // ── Try again — 48dp touch target, bottom-right ───────────────────
            if (showTryAgain)
              Positioned(
                bottom: 20,
                right: 40,
                child: SizedBox(
                  height: 48,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(88, 48),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                    onPressed: _tryAgain,
                    child: Text(
                      'Try again',
                      style: AppTextStyles.bodyMuted(14),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Blind phase ───────────────────────────────────────────────────────────────

  Widget _buildBlindPhase() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Accord ${_currentIndex + 1}',
          style: AppTextStyles.headingGold(52),
        ),
        const SizedBox(height: 16),
        Text(
          'Smell the strip before revealing',
          style: AppTextStyles.bodyMuted(14),
        ),
        const SizedBox(height: 52),
        GestureDetector(
          onTap: _reveal,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 40, vertical: 18),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.accent, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Reveal',
              style: AppTextStyles.headingGold(20),
            ),
          ),
        ),
      ],
    );
  }

  // ── Revealed phase ────────────────────────────────────────────────────────────

  Widget _buildRevealedPhase() {
    final accord = _current;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'What is this accord?',
          style: AppTextStyles.body(16, color: AppColors.neutral),
        ),
        const SizedBox(height: 36),

        // Option cards — staggered fade + slide in
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(accord.options.length, (i) {
            final opt = accord.options[i];
            return AnimatedOpacity(
              duration: const Duration(milliseconds: 400),
              opacity: _cardVisible[i] ? 1.0 : 0.0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 400),
                offset:
                    _cardVisible[i] ? Offset.zero : const Offset(0, 0.15),
                curve: Curves.easeOut,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AccordCard(
                    imageName: opt.imageName,
                    label: opt.label,
                    state: _cardState(opt.imageName),
                    onTap: () => _selectOption(opt.imageName),
                  ),
                ),
              ),
            );
          }),
        ),

        const SizedBox(height: 32),

        // Next / Continue button — always visible once an answer is selected.
        if (_selectedImageName != null)
          OsmiButton(
            label: _currentIndex < kAccords.length - 1
                ? 'Next Accord'
                : 'Continue',
            onPressed: _advance,
            style: OsmiButtonStyle.filled,
            fontSize: 15,
          ),
      ],
    );
  }
}
