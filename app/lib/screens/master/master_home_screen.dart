import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/session_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/email_check.dart';
import '../../utils/session_manager.dart';
import '../../utils/stored_color.dart';
import '../../widgets/master_save_banner.dart';
import '../welcome_screen.dart';
import 'master_participant_screen.dart';

class MasterHomeScreen extends StatelessWidget {
  const MasterHomeScreen({super.key});

  static const _bg   = Color(0xFF2C2C2C);
  static const _gold = Color(0xFFC9963A);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: _bg,
        body: Column(
          children: [
            const MasterSaveBanner(),
            const _TopBar(),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: SessionManager.getActiveParticipants(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: _gold,
                        strokeWidth: 1.5,
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Connection error',
                        style: GoogleFonts.jost(
                          fontSize: 14,
                          color: _gold.withValues(alpha: 0.5),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    );
                  }

                  final participants = snapshot.data ?? [];

                  if (participants.isEmpty) {
                    return Center(
                      child: Text(
                        'Waiting for participants...',
                        style: GoogleFonts.jost(
                          fontSize: 16,
                          color: _gold.withValues(alpha: 0.55),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    );
                  }

                  return _ParticipantGrid(participants: participants);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Top bar ──────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar();
  static const _gold = Color(0xFFC9963A);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: _gold.withValues(alpha: 0.25), width: 1),
        ),
      ),
      child: Row(
        children: [
          const Spacer(),
          Text(
            'OSMI LAB  —  MASTER',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 18,
              color: _gold,
              letterSpacing: 3,
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pushReplacement(
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => const WelcomeScreen(),
                    transitionsBuilder: (_, anim, __, child) =>
                        FadeTransition(opacity: anim, child: child),
                    transitionDuration: const Duration(milliseconds: 400),
                  ),
                ),
                child: Text(
                  'Exit',
                  style: GoogleFonts.jost(
                    fontSize: 13,
                    color: _gold.withValues(alpha: 0.55),
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Participant grid ─────────────────────────────────────────────────────────

class _ParticipantGrid extends StatelessWidget {
  final List<Map<String, dynamic>> participants;
  const _ParticipantGrid({required this.participants});

  @override
  Widget build(BuildContext context) {
    const pad = EdgeInsets.all(16.0);
    const gap = 12.0;
    final count = participants.length;

    // A single row of equal-width, full-height cards.
    Widget cardRow(List<Map<String, dynamic>> items) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: gap),
          Expanded(child: _ParticipantCard(data: items[i])),
        ],
      ],
    );

    return Padding(
      padding: pad,
      // 5 participants → 3-column top row + 2-column bottom row.
      // 1-4 → single row with N equal columns, filling full height.
      child: count == 5
          ? Column(children: [
              Expanded(child: cardRow(participants.sublist(0, 3))),
              const SizedBox(height: gap),
              Expanded(child: cardRow(participants.sublist(3))),
            ])
          : Column(children: [
              Expanded(child: cardRow(participants)),
            ]),
    );
  }
}

// ─── Single participant card ──────────────────────────────────────────────────

class _ParticipantCard extends StatefulWidget {
  final Map<String, dynamic> data;
  const _ParticipantCard({required this.data});

  @override
  State<_ParticipantCard> createState() => _ParticipantCardState();
}

class _ParticipantCardState extends State<_ParticipantCard>
    with SingleTickerProviderStateMixin {
  static const _gold    = Color(0xFFC9963A);
  static const _linen   = Color(0xFFF5F0E8);
  static const _charcoal = Color(0xFF2C2C2C);
  static const _muted   = Color(0xFF8A8070);

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  bool _threeStarExpanded = false;
  bool _twoStarExpanded   = false;
  bool _oneStarExpanded   = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseAnim = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    _maybePulse();
  }

  @override
  void didUpdateWidget(_ParticipantCard old) {
    super.didUpdateWidget(old);
    _maybePulse();
  }

  void _maybePulse() {
    final participantFinished = widget.data['participantFinished'] as bool? ?? false;
    if (participantFinished && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!participantFinished) {
      _pulseCtrl.stop();
      _pulseCtrl.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _showResendDialog(
    BuildContext context, {
    required String sessionId,
    required String name,
    required String prefillEmail,
  }) async {
    final emailCtrl = TextEditingController(text: prefillEmail);
    bool sending = false;
    String? status; // null | 'success' | 'queued' | 'invalid'

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: const Color(0xFF3A3530),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Resend to $name',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 20,
              color: _gold,
              fontWeight: FontWeight.w500,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                style: GoogleFonts.jost(fontSize: 14, color: _linen),
                cursorColor: _gold,
                decoration: InputDecoration(
                  hintText: 'Email address',
                  hintStyle: GoogleFonts.jost(fontSize: 14, color: _muted),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: _gold.withValues(alpha: 0.4)),
                  ),
                  focusedBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: _gold, width: 1.5),
                  ),
                ),
              ),
              if (status == 'success') ...[
                const SizedBox(height: 12),
                Text(
                  '✓ Resend requested. It will be sent within a minute.',
                  style: GoogleFonts.jost(
                    fontSize: 13,
                    color: const Color(0xFF4CAF50),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else if (status == 'queued') ...[
                const SizedBox(height: 12),
                Text(
                  'Not saved yet. Check the wifi: it will keep retrying and '
                  'be sent once it goes through.',
                  style: GoogleFonts.jost(fontSize: 13, color: Colors.orangeAccent),
                ),
              ] else if (status == 'invalid') ...[
                const SizedBox(height: 12),
                Text(
                  'Please enter a valid email address.',
                  style: GoogleFonts.jost(fontSize: 13, color: Colors.redAccent),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel',
                  style: GoogleFonts.jost(fontSize: 14, color: _muted)),
            ),
            TextButton(
              onPressed: sending
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim();
                      if (email.isEmpty) return;
                      if (!looksLikeEmail(email)) {
                        setS(() => status = 'invalid');
                        return;
                      }
                      setS(() { sending = true; status = null; });

                      // The email is sent by the studio's Apps Script, which
                      // reads this request from the session (formulaGrams, else
                      // masterFormula) and mails the address saved here.
                      final request = await SessionManager.requestFormulaEmail(
                        sessionId: sessionId,
                        email: email,
                      );
                      setS(() {
                        sending = false;
                        status = request.saved ? 'success' : 'queued';
                      });
                    },
              child: sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFFC9963A)),
                    )
                  : Text(
                      'Send',
                      style: GoogleFonts.jost(
                        fontSize: 14,
                        color: _gold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
    emailCtrl.dispose();
  }

  Future<void> _confirmRemove(BuildContext context, String sessionId, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF3A3530),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Remove $name?',
          style: GoogleFonts.cormorantGaramond(
            fontSize: 20,
            color: _gold,
            fontWeight: FontWeight.w500,
          ),
        ),
        content: Text(
          'Remove $name from this session? Their data will remain saved.',
          style: GoogleFonts.jost(
            fontSize: 14,
            color: _linen.withValues(alpha: 0.8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel',
                style: GoogleFonts.jost(fontSize: 14, color: _muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Remove',
                style: GoogleFonts.jost(
                  fontSize: 14,
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                )),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await SessionManager.removeParticipant(sessionId: sessionId);
    }
  }

  String _inferStage(Map<String, dynamic> data) {
    if (data['participantFinished'] == true) return 'Completed';
    if (data['emailSent'] == true) return 'Done';
    if (data['masterFinished'] == true) return 'Summary';
    final mf = data['masterFormula'] as Map? ?? {};
    if (mf.isNotEmpty) return 'Formula Builder';
    if ((data['chosenBase'] as String? ?? '').isNotEmpty) return 'Formula';
    final ca = data['colorAssociations'] as Map? ?? {};
    if (ca.isNotEmpty) return 'Colors';
    final aa = data['accordAnswers'] as Map? ?? {};
    if (aa.isNotEmpty) return 'Accords';
    final cats = data['materialCategories'] as Map? ?? {};
    if (cats.isNotEmpty) return 'Materials';
    return 'Welcome';
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final name                = data['participantName'] as String? ?? '—';
    final sessionId           = data['id'] as String;
    final base                = data['chosenBase'] as String? ?? '';
    final masterFormula       = (data['masterFormula'] as Map<String, dynamic>?) ?? {};
    final masterFinished      = data['masterFinished'] as bool? ?? false;
    final emailSent           = data['emailSent'] as bool? ?? false;
    final participantFinished = data['participantFinished'] as bool? ?? false;
    final participantEmail    = data['participantEmail'] as String? ?? '';
    final perfumeName         = data['perfumeName'] as String? ?? '';
    final materialRatings = (data['materialRatings'] as Map<String, dynamic>?) ?? {};
    final colorAssociations =
        (data['colorAssociations'] as Map<String, dynamic>?) ?? {};
    final accordAnswers   = (data['accordAnswers'] as Map<String, dynamic>?) ?? {};

    final baseLabel = base == '4160tuesdays' ? '4160 Tuesdays' : '';

    final stage = _inferStage(data);
    final baseChosen = base.isNotEmpty;

    // All rated materials sorted by rating desc (no cap — 1-star included)
    final starredEntries = materialRatings.entries
        .where((e) => (e.value as num? ?? 0).toInt() > 0)
        .toList()
      ..sort((a, b) => (b.value as num).compareTo(a.value as num));

    // Resolve accord answers to human-readable labels
    final resolvedAccords = <_AccordResult>[];
    for (final entry in accordAnswers.entries) {
      final accord = kAccords.firstWhere(
        (a) => a.name == entry.key,
        orElse: () => kAccords.first,
      );
      final chosenOption = accord.options.firstWhere(
        (o) => o.imageName == entry.value,
        orElse: () => accord.options.first,
      );
      resolvedAccords.add(_AccordResult(
        chosenLabel: chosenOption.label,
        correct: entry.value == accord.correctImageName,
      ));
    }

    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (context, _) {
        final borderColor = participantFinished
            ? const Color(0xFF4CAF50).withValues(alpha: _pulseAnim.value)
            : masterFinished
                ? _gold.withValues(alpha: 0.5)
                : Colors.transparent;
        final borderWidth = (participantFinished || masterFinished) ? 2.0 : 0.0;

        return GestureDetector(
          // ── CHANGE 3: block entry until base is chosen ──────────
          onTap: () {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MasterParticipantScreen(
                sessionId: sessionId,
                participantName: name,
                chosenBase: base,
                initialFormula: masterFormula
                    .map((k, v) => MapEntry(k, (v as num).toDouble())),
                masterFinished: masterFinished,
                materialRatings: materialRatings,
                accordAnswers: accordAnswers,
                colorAssociations: colorAssociations,
              ),
            ));
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _linen,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: participantFinished
                  ? [
                      BoxShadow(
                        color: const Color(0xFF4CAF50)
                            .withValues(alpha: _pulseAnim.value * 0.45),
                        blurRadius: 16,
                        spreadRadius: 3,
                      )
                    ]
                  : masterFinished
                      ? [
                          BoxShadow(
                            color: _gold.withValues(alpha: 0.25),
                            blurRadius: 12,
                            spreadRadius: 2,
                          )
                        ]
                      : null,
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Name + stage pill ──────────────────────────
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 22,
                              color: _charcoal,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _charcoal.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            stage,
                            style: GoogleFonts.jost(
                              fontSize: 10,
                              color: _charcoal.withValues(alpha: 0.6),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 26),
                      ],
                    ),

                    // ── Base label ─────────────────────────────────
                    if (baseLabel.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        baseLabel,
                        style: GoogleFonts.jost(fontSize: 11, color: _muted),
                      ),
                    ] else ...[
                      const SizedBox(height: 2),
                      Text(
                        'Choosing base...',
                        style: GoogleFonts.jost(
                          fontSize: 11,
                          color: _muted.withValues(alpha: 0.6),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),
                    Divider(height: 1, color: _gold.withValues(alpha: 0.25)),
                    const SizedBox(height: 10),

                    // ── Sections ───────────────────────────────────
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [

                            // ── FAVOURITES — 3-tier collapsible ────
                            if (starredEntries.isNotEmpty) ...[
                              _miniLabel('Favourites'),
                              const SizedBox(height: 6),

                              // ── 3-star: collapsible ─────────────────
                              ..._buildStarTier(
                                entries: starredEntries
                                    .where((e) =>
                                        (e.value as num).toInt() == 3)
                                    .toList(),
                                stars: 3,
                                expanded: _threeStarExpanded,
                                onToggle: () => setState(
                                    () => _threeStarExpanded =
                                        !_threeStarExpanded),
                              ),

                              // ── 2-star: collapsible ─────────────────
                              ..._buildStarTier(
                                entries: starredEntries
                                    .where((e) =>
                                        (e.value as num).toInt() == 2)
                                    .toList(),
                                stars: 2,
                                expanded: _twoStarExpanded,
                                onToggle: () => setState(
                                    () => _twoStarExpanded =
                                        !_twoStarExpanded),
                              ),

                              // ── 1-star: collapsible ─────────────────
                              ..._buildStarTier(
                                entries: starredEntries
                                    .where((e) =>
                                        (e.value as num).toInt() == 1)
                                    .toList(),
                                stars: 1,
                                expanded: _oneStarExpanded,
                                onToggle: () => setState(
                                    () => _oneStarExpanded =
                                        !_oneStarExpanded),
                              ),

                              const SizedBox(height: 6),
                            ],

                            // ── ACCORDS ────────────────────────────
                            if (resolvedAccords.isNotEmpty) ...[
                              _miniLabel('Accords'),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: resolvedAccords.map((r) {
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        r.correct
                                            ? Icons.check_rounded
                                            : Icons.close_rounded,
                                        size: 13,
                                        color: r.correct
                                            ? AppColors.correctAnswer
                                            : AppColors.wrongAnswer,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        r.chosenLabel,
                                        style: GoogleFonts.jost(
                                          fontSize: 11,
                                          color: _charcoal,
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // ── COLORS ─────────────────────────────
                            if (colorAssociations.isNotEmpty) ...[
                              _miniLabel('Colors'),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 12,
                                runSpacing: 5,
                                // Fixed order (kColorMaterials), then any older
                                // extras; an empty slot keeps the order stable.
                                children: orderedColorSlots(colorAssociations)
                                    .map((slot) {
                                  final c = slot.color;
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Rounded rectangle swatch
                                      Container(
                                        width: 20,
                                        height: 13,
                                        decoration: BoxDecoration(
                                          color: c,
                                          borderRadius:
                                              BorderRadius.circular(3),
                                          border: Border.all(
                                            color: Colors.black.withValues(
                                                alpha: c == null ? 0.25 : 0.1),
                                            width: 0.5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        slot.material,
                                        style: GoogleFonts.jost(
                                          fontSize: 11,
                                          color: c == null
                                              ? _charcoal.withValues(alpha: 0.4)
                                              : _charcoal,
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // ── Status badges ──────────────────────────────
                    const SizedBox(height: 8),
                    if (participantFinished) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4CAF50).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF4CAF50)
                                .withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: Color(0xFF4CAF50),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '$name finished their session',
                                style: GoogleFonts.jost(
                                  fontSize: 11,
                                  color: const Color(0xFF4CAF50),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _showResendDialog(
                                context,
                                sessionId: sessionId,
                                name: name,
                                prefillEmail: participantEmail,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4CAF50)
                                      .withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.send_outlined,
                                      size: 10,
                                      color: Color(0xFF4CAF50),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Resend',
                                      style: GoogleFonts.jost(
                                        fontSize: 10,
                                        color: const Color(0xFF4CAF50),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          if (masterFinished)
                            _badge(
                              Icons.check_circle_outline,
                              'Formula sent',
                              AppColors.correctAnswer,
                            ),
                          if (masterFinished && emailSent)
                            const SizedBox(width: 6),
                          if (emailSent)
                            _badge(
                              Icons.mark_email_read_outlined,
                              'Email sent',
                              AppColors.accent,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),

                // ── Remove (X) button top-right — 48dp touch area ──────────
                Positioned(
                  top: 0,
                  right: 0,
                  child: Tooltip(
                    message: 'Remove participant',
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: GestureDetector(
                        onTap: () => _confirmRemove(context, sessionId, name),
                        child: Center(
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2C2C2C),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Returns 0-3 widgets for one star tier.
  /// [onToggle] == null means always-expanded (3-star tier).
  List<Widget> _buildStarTier({
    required List<MapEntry<String, dynamic>> entries,
    required int stars,
    required bool expanded,
    required VoidCallback? onToggle,
  }) {
    if (entries.isEmpty) return const [];

    final starStr = '★' * stars;
    final count   = entries.length;
    final label   = '$starStr  $count material${count == 1 ? '' : 's'}';
    final isAlwaysOpen = onToggle == null;

    return [
      if (!isAlwaysOpen)
        GestureDetector(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Text(
                  label,
                  style: GoogleFonts.jost(
                    fontSize: 10,
                    color: stars == 2 ? _charcoal.withValues(alpha: 0.6) : _muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 14,
                  color: _muted,
                ),
              ],
            ),
          ),
        ),
      if (isAlwaysOpen || expanded) ...[
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: entries
              .map((e) => _starChip(e.key, stars))
              .toList(),
        ),
        const SizedBox(height: 4),
      ],
    ];
  }

  Widget _starChip(String label, int stars) {
    final borderColor = stars == 3
        ? _gold
        : stars == 2
            ? _charcoal.withValues(alpha: 0.4)
            : _muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: borderColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor.withValues(alpha: 0.35), width: 1),
      ),
      child: Text(
        label,
        style: GoogleFonts.jost(fontSize: 11, color: _charcoal),
      ),
    );
  }

  Widget _miniLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.jost(
        fontSize: 9,
        color: _muted,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _badge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.jost(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Accord result model ──────────────────────────────────────────────────────

class _AccordResult {
  final String chosenLabel;
  final bool correct;
  const _AccordResult({required this.chosenLabel, required this.correct});
}
