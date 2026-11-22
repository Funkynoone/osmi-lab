import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/session_data.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session_manager.dart';
import '../widgets/osmi_button.dart';
import 'formula_name_screen.dart';

class FormulaBuilderScreen extends StatefulWidget {
  const FormulaBuilderScreen({super.key});

  @override
  State<FormulaBuilderScreen> createState() => _FormulaBuilderScreenState();
}

class _FormulaBuilderScreenState extends State<FormulaBuilderScreen> {
  StreamSubscription<DocumentSnapshot>? _formulaSub;
  bool _navigating = false;
  bool _finishing  = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startListening());
  }

  void _startListening() {
    final sessionId = context.read<SessionProvider>().session.sessionId;
    if (sessionId.isEmpty) return;

    _formulaSub = FirebaseFirestore.instance
        .collection('sessions')
        .doc(sessionId)
        .snapshots()
        .listen(_handleSnapshot, onError: (e) {
      debugPrint('FormulaBuilder Firebase error: $e');
    });
  }

  void _handleSnapshot(DocumentSnapshot snapshot) {
    if (!snapshot.exists || !mounted || _navigating) return;
    final data = snapshot.data() as Map<String, dynamic>?;
    if (data == null) return;

    final rawFormula = (data['masterFormula'] as Map<String, dynamic>?) ?? {};
    if (rawFormula.isNotEmpty) {
      final provider = context.read<SessionProvider>();
      for (final entry in rawFormula.entries) {
        provider.setFormulaGrams(entry.key, (entry.value as num).toDouble());
      }
    }

    final masterFinished = data['masterFinished'] as bool? ?? false;
    if (masterFinished && !_navigating) {
      _navigating = true;
      _formulaSub?.cancel();
      _applyFormulaAndNavigate(rawFormula);
    }
  }

  Future<void> _applyFormulaAndNavigate(Map<String, dynamic> rawFormula) async {
    try {
      final provider  = context.read<SessionProvider>();
      final sessionId = provider.session.sessionId;

      final Map<String, double> formulaGrams = rawFormula.isNotEmpty
          ? rawFormula.map((k, v) => MapEntry(k, (v as num).toDouble()))
          : {
              for (final e in provider.session.formulaGrams.entries)
                if (e.value > 0) e.key: e.value,
            };

      final Map<String, double> effectiveMap =
          formulaGrams.map((k, v) => MapEntry(k, v * dilutionOf(k)));
      final totalEffective = effectiveMap.values.fold(0.0, (s, v) => s + v);
      final Map<String, double> formulaPercentages = totalEffective > 0
          ? effectiveMap.map((k, v) => MapEntry(k, (v / totalEffective) * 100))
          : {};

      for (final e in formulaGrams.entries) {
        provider.setFormulaGrams(e.key, e.value);
      }
      provider.setFormulaNormalized(formulaPercentages);

      await SessionManager.finishFormula(
        sessionId: sessionId,
        formulaGrams: formulaGrams,
        formulaPercentages: formulaPercentages,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        pageBuilder: (_, __, ___) => const FormulaNameScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 800),
      ));
    } catch (e) {
      debugPrint('_applyFormulaAndNavigate error: $e');
      _navigating = false;
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _finishFormula() async {
    if (_finishing || _navigating) return;
    setState(() => _finishing = true);
    _navigating = true;
    _formulaSub?.cancel();

    try {
      final provider  = context.read<SessionProvider>();
      final sessionId = provider.session.sessionId;

      Map<String, dynamic> rawFormula = {};
      if (sessionId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('sessions')
            .doc(sessionId)
            .get();
        rawFormula = (doc.data()?['masterFormula'] as Map<String, dynamic>?) ?? {};
      }

      await _applyFormulaAndNavigate(rawFormula);
    } catch (e) {
      debugPrint('_finishFormula error: $e');
      _navigating = false;
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  void dispose() {
    _formulaSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Consumer<SessionProvider>(
          builder: (ctx, provider, _) {
            final session   = provider.session;
            final baseGrams = provider.baseGrams;
            final total     = provider.totalGrams;

            // All formula entries from local provider (kept in sync with Firebase)
            final allEntries = session.formulaGrams.entries
                .where((e) => e.value > 0)
                .toList();

            // Split into base and added
            final baseEntries  = allEntries.where((e) =>  baseGrams.containsKey(e.key)).toList();
            final addedEntries = allEntries.where((e) => !baseGrams.containsKey(e.key)).toList();

            // Starred materials from materialRatings
            final ratings = session.materialRatings;
            final stars3 = ratings.entries.where((e) => e.value == 3).map((e) => e.key).toList()..sort();
            final stars2 = ratings.entries.where((e) => e.value == 2).map((e) => e.key).toList()..sort();
            final stars1 = ratings.entries.where((e) => e.value == 1).map((e) => e.key).toList()..sort();
            final totalStarred = stars3.length + stars2.length + stars1.length;

            return SafeArea(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── LEFT COLUMN (55%) ──────────────────────────────────────
                  Expanded(
                    flex: 55,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(40, 40, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title
                          Text(
                            'Your Formula',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 32,
                              color: AppColors.accent,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Subtitle
                          Text(
                            'by ${session.participantName}',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 14,
                              color: AppColors.neutral,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Gold divider
                          Container(
                            height: 1,
                            color: AppColors.accent.withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 20),

                          // Formula table
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Base ingredients
                                  ...baseEntries.map((e) => _FormulaRow(
                                        name: e.key,
                                        grams: e.value,
                                        isBase: true,
                                      )),

                                  // Divider between base and added
                                  if (addedEntries.isNotEmpty) ...[
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      child: Container(
                                        height: 1,
                                        color: AppColors.accent.withValues(alpha: 0.2),
                                      ),
                                    ),
                                    ...addedEntries.map((e) => _FormulaRow(
                                          name: e.key,
                                          grams: e.value,
                                          isBase: false,
                                        )),
                                  ],

                                  if (allEntries.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        'Waiting for materials…',
                                        style: GoogleFonts.jost(
                                          fontSize: 14,
                                          color: AppColors.neutral,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          // Total
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: RichText(
                              text: TextSpan(
                                style: GoogleFonts.cormorantGaramond(
                                  fontSize: 18,
                                  color: AppColors.neutral,
                                ),
                                children: [
                                  const TextSpan(text: 'Total:  '),
                                  TextSpan(
                                    text: '${total.toStringAsFixed(2)} g',
                                    style: GoogleFonts.cormorantGaramond(
                                      fontSize: 18,
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Finish button
                          _finishing
                              ? const SizedBox(
                                  height: 52,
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
                                  label: 'Finish Formula',
                                  onPressed: _finishFormula,
                                  style: OsmiButtonStyle.gold,
                                  width: double.infinity,
                                  fontSize: 16,
                                ),
                        ],
                      ),
                    ),
                  ),

                  // ── RIGHT COLUMN (45%) ─────────────────────────────────────
                  Expanded(
                    flex: 45,
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(0, 24, 24, 24),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryBackground,
                        borderRadius: const BorderRadius.only(
                          topLeft:    Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          topRight:   Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Title
                            Text(
                              'Your Favourites',
                              style: GoogleFonts.cormorantGaramond(
                                fontSize: 22,
                                color: AppColors.primaryText,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            // Subtitle
                            Text(
                              'materials you loved',
                              style: GoogleFonts.jost(
                                fontSize: 12,
                                color: AppColors.neutral,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Divider
                            Container(
                              height: 1,
                              color: AppColors.accent.withValues(alpha: 0.35),
                            ),
                            const SizedBox(height: 16),

                            // Starred content
                            Expanded(
                              child: SingleChildScrollView(
                                child: totalStarred == 0
                                    ? Text(
                                        'No favourites recorded yet',
                                        style: GoogleFonts.cormorantGaramond(
                                          fontSize: 15,
                                          color: AppColors.neutral,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      )
                                    : Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (stars3.isNotEmpty) ...[
                                            _StarTierLabel(
                                              stars: '★★★',
                                              color: AppColors.accent,
                                            ),
                                            const SizedBox(height: 8),
                                            _StarChipWrap(
                                              materials: stars3,
                                              totalCount: totalStarred,
                                              chipColor: AppColors.accent.withValues(alpha: 0.15),
                                              textColor: AppColors.accentAccessible,
                                              borderColor: AppColors.accent.withValues(alpha: 0.4),
                                            ),
                                            const SizedBox(height: 16),
                                          ],
                                          if (stars2.isNotEmpty) ...[
                                            _StarTierLabel(
                                              stars: '★★',
                                              color: const Color(0xFFB8892A),
                                            ),
                                            const SizedBox(height: 8),
                                            _StarChipWrap(
                                              materials: stars2,
                                              totalCount: totalStarred,
                                              chipColor: const Color(0xFFF5EDD8),
                                              textColor: const Color(0xFF8B6520),
                                              borderColor: const Color(0xFFCFAA5A).withValues(alpha: 0.5),
                                            ),
                                            const SizedBox(height: 16),
                                          ],
                                          if (stars1.isNotEmpty) ...[
                                            _StarTierLabel(
                                              stars: '★',
                                              color: const Color(0xFFD4B87A),
                                            ),
                                            const SizedBox(height: 8),
                                            _StarChipWrap(
                                              materials: stars1,
                                              totalCount: totalStarred,
                                              chipColor: const Color(0xFFF0EAD8),
                                              textColor: AppColors.neutral,
                                              borderColor: AppColors.neutral.withValues(alpha: 0.3),
                                            ),
                                          ],
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ── Formula row widget ────────────────────────────────────────────────────────

class _FormulaRow extends StatelessWidget {
  final String name;
  final double grams;
  final bool   isBase;

  const _FormulaRow({
    required this.name,
    required this.grams,
    required this.isBase,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    name,
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 20,
                      color: AppColors.primaryText,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                if (isBase) ...[
                  const SizedBox(width: 8),
                  Text(
                    'BASE',
                    style: GoogleFonts.jost(
                      fontSize: 9,
                      color: AppColors.neutral,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${grams.toStringAsFixed(2)} g',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 18,
              color: AppColors.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Star tier label ───────────────────────────────────────────────────────────

class _StarTierLabel extends StatelessWidget {
  final String stars;
  final Color  color;

  const _StarTierLabel({required this.stars, required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      stars,
      style: GoogleFonts.jost(
        fontSize: 13,
        color: color,
        fontWeight: FontWeight.w600,
        letterSpacing: 3,
      ),
    );
  }
}

// ── Star chip wrap ────────────────────────────────────────────────────────────

class _StarChipWrap extends StatelessWidget {
  final List<String> materials;
  final int          totalCount;
  final Color        chipColor;
  final Color        textColor;
  final Color        borderColor;

  const _StarChipWrap({
    required this.materials,
    required this.totalCount,
    required this.chipColor,
    required this.textColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    // Smart sizing based on total starred count
    final double fontSize;
    final double padH;
    final double padV;
    final double spacing;

    if (totalCount <= 5) {
      fontSize = 15; padH = 16; padV = 10; spacing = 8;
    } else if (totalCount <= 10) {
      fontSize = 13; padH = 12; padV = 8;  spacing = 6;
    } else if (totalCount <= 15) {
      fontSize = 12; padH = 10; padV = 6;  spacing = 5;
    } else {
      fontSize = 11; padH = 8;  padV = 4;  spacing = 4;
    }

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: materials.map((mat) {
        return Container(
          padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
          decoration: BoxDecoration(
            color: chipColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            mat,
            style: GoogleFonts.jost(
              fontSize: fontSize,
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
      }).toList(),
    );
  }
}
