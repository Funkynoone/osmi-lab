import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/session_data.dart' show dilutionLabel;
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';
import '../utils/email_check.dart';
import '../utils/session_manager.dart';
import '../widgets/osmi_logo.dart';
import '../widgets/save_checkpoint.dart';
import 'goodbye_screen.dart';

class FormulaSummaryScreen extends StatefulWidget {
  const FormulaSummaryScreen({super.key});

  @override
  State<FormulaSummaryScreen> createState() => _FormulaSummaryScreenState();
}

class _FormulaSummaryScreenState extends State<FormulaSummaryScreen> {
  final _emailController = TextEditingController();
  bool _saved = false;
  bool _sending = false;
  bool _skipping = false; // "Finish session without email" in progress
  // null = idle, 'sending', 'success', 'slow', 'invalid', 'error'
  String? _sendStatus;
  String _emailMessage = ''; // friendly text for 'error'
  String? _requestId;
  bool _leaving = false;
  StreamSubscription<Map<String, dynamic>?>? _emailSub;
  Timer? _slowTimer;

  /// If the email script has not reported back after this long, tell the
  /// participant their request is saved and let them finish.
  static const _slowAfter = Duration(seconds: 150);

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _stopWatching();
    _emailController.dispose();
    super.dispose();
  }

  void _stopWatching() {
    _emailSub?.cancel();
    _emailSub = null;
    _slowTimer?.cancel();
    _slowTimer = null;
  }

  Future<void> _saveSession(SessionProvider provider) async {
    if (_saved) return;
    final session = provider.session;

    try {
      final prefs = await SharedPreferences.getInstance();
      final dateStr = session.sessionDate
          .toIso8601String()
          .substring(0, 10);
      final key =
          'session_${session.participantName}_$dateStr';
      await prefs.setString(key, session.toJsonString());
      setState(() => _saved = true);
    } catch (_) {}
  }

  /// Writes an email request onto the session (through the reliable write
  /// queue). The studio's Apps Script sends the email and reports back through
  /// emailStatus, which is watched here.
  Future<void> _sendEmail(SessionProvider provider) async {
    final toEmail = _emailController.text.trim();
    if (toEmail.isEmpty || _sending || _skipping || _leaving) return;
    if (!looksLikeEmail(toEmail)) {
      setState(() => _sendStatus = 'invalid');
      return;
    }

    final sessionId = provider.session.sessionId;
    if (sessionId.isEmpty) {
      setState(() {
        _sendStatus = 'error';
        _emailMessage = _genericEmailError;
      });
      return;
    }

    setState(() {
      _sending = true;
      _sendStatus = 'sending';
    });
    _stopWatching();

    final request = await SessionManager.requestFormulaEmail(
      sessionId: sessionId,
      email: toEmail,
    );
    if (!mounted) return;
    _requestId = request.requestId;

    _emailSub = SessionManager.watchSession(sessionId).listen(
      (data) => _onSessionUpdate(data, toEmail, provider),
      // Connection trouble: keep waiting; the slow timer below covers it.
      onError: (Object _) {},
    );
    _slowTimer = Timer(_slowAfter, () => _finish('slow', toEmail, provider));
  }

  void _onSessionUpdate(
    Map<String, dynamic>? data,
    String toEmail,
    SessionProvider provider,
  ) {
    if (data == null || data['requestId'] != _requestId) return;
    final status = data['emailStatus'] as String? ?? '';
    if (status == 'sent' && data['emailProcessedRequestId'] == _requestId) {
      _finish('success', toEmail, provider);
    } else if (status == 'error' && data['emailRequested'] != true) {
      // Final failure (the script keeps emailRequested true while it retries).
      _fail(data['emailError'] as String? ?? '');
    }
  }

  static const _genericEmailError =
      "We couldn't send your email just now. Please try again, or finish "
      "without email and we'll send it to you.";

  void _fail(String code) {
    _stopWatching();
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sendStatus = 'error';
      _emailMessage = code.toLowerCase().contains('invalid email')
          ? "That email address doesn't look right. Please check it and try again."
          : _genericEmailError;
    });
  }

  /// 'success' (the script confirmed) or 'slow' (request saved, not confirmed
  /// yet): show the message, mark the participant finished, say goodbye.
  Future<void> _finish(
    String status,
    String toEmail,
    SessionProvider provider,
  ) async {
    if (_leaving) return;
    _leaving = true;
    _stopWatching();
    if (!mounted) return;
    setState(() => _sendStatus = status);

    final session = provider.session;
    await SessionManager.markParticipantFinished(
      sessionId: session.sessionId,
      participantEmail: toEmail,
    );

    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    await ensureSessionSaved(context);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => GoodbyeScreen(
          participantName: session.participantName,
          perfumeName: session.perfumeName,
        ),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 800),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Consumer<SessionProvider>(
          builder: (ctx, provider, _) {
            final session = provider.session;
            final total = provider.totalGrams;

            return Row(
              children: [
                // Left: label visual
                Expanded(
                  flex: 4,
                  child: _buildLabel(
                    session.participantName,
                    session.perfumeName,
                  ),
                ),
                // Divider
                Container(
                  width: 1,
                  color: AppColors.neutral.withOpacity(0.2),
                  margin:
                      const EdgeInsets.symmetric(vertical: 40),
                ),
                // Right: formula + email
                Expanded(
                  flex: 5,
                  child: _buildFormulaPanel(
                      context, provider, session.formulaGrams, total),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLabel(String participantName, String perfumeName) {
    final displayName = perfumeName.isEmpty ? 'Untitled' : perfumeName;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF5F0E8),
            Color(0xFFEDE8DC),
          ],
        ),
      ),
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 60, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            OsmiLogo(size: 72, color: AppColors.primaryText),
            const SizedBox(height: 40),
            // Perfume name (read-only from provider)
            Text(
              displayName,
              textAlign: TextAlign.center,
              style: GoogleFonts.cormorantGaramond(
                fontSize: 36,
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'by $participantName',
              style: AppTextStyles.bodyItalic(16),
            ),
            const SizedBox(height: 8),
            Text(
              DateTime.now().toIso8601String().substring(0, 10),
              style: AppTextStyles.bodyMuted(12),
            ),
            const SizedBox(height: 48),
            // Decorative line
            Container(
              width: 80,
              height: 1,
              color: AppColors.accent.withOpacity(0.4),
            ),
            const SizedBox(height: 12),
            Text(
              'Essence & Workshops',
              style: GoogleFonts.cormorantGaramond(
                fontSize: 13,
                color: AppColors.neutral,
                letterSpacing: 2.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormulaPanel(
    BuildContext context,
    SessionProvider provider,
    Map<String, double> formulaGrams,
    double total,
  ) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: 48, vertical: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Text('Formula', style: AppTextStyles.heading(24)),
              const Spacer(),
              Consumer<SessionProvider>(
                builder: (_, prov, __) => TextButton.icon(
                  onPressed: () => _saveSession(prov),
                  icon: Icon(
                    _saved ? Icons.check_circle : Icons.save_alt,
                    color: _saved
                        ? AppColors.correctAnswer
                        : AppColors.neutral,
                    size: 18,
                  ),
                  label: Text(
                    _saved ? 'Saved' : 'Save',
                    style: AppTextStyles.body(13,
                        color: _saved
                            ? AppColors.correctAnswer
                            : AppColors.neutral),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Formula list
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: AppDecorations.card(),
              child: formulaGrams.isEmpty
                  ? Center(
                      child: Text(
                        'No materials added yet.',
                        style: AppTextStyles.bodyMuted(14),
                      ),
                    )
                  : ListView(
                      children: [
                        // Header row
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'MATERIAL',
                                  style: AppTextStyles.label(10),
                                ),
                              ),
                              SizedBox(
                                width: 70,
                                child: Text(
                                  'GRAMS',
                                  textAlign: TextAlign.right,
                                  style: AppTextStyles.label(10),
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                child: Text(
                                  '%',
                                  textAlign: TextAlign.right,
                                  style: AppTextStyles.label(10),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          color:
                              AppColors.neutral.withOpacity(0.2),
                          height: 1,
                        ),
                        const SizedBox(height: 8),
                        ...formulaGrams.entries.map((e) {
                          final pct = provider.percentageOf(e.key)
                              .toStringAsFixed(1);
                          final dLabel = dilutionLabel(e.key);
                          return Padding(
                            padding:
                                const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.key,
                                        style: AppTextStyles.body(14),
                                      ),
                                      Text(
                                        '$dLabel dilution',
                                        style: AppTextStyles.bodyMuted(10),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 70,
                                  child: Text(
                                    '${e.value.toStringAsFixed(2)}g',
                                    textAlign: TextAlign.right,
                                    style: AppTextStyles.body(14,
                                        color: AppColors.neutral),
                                  ),
                                ),
                                SizedBox(
                                  width: 60,
                                  child: Text(
                                    '$pct%',
                                    textAlign: TextAlign.right,
                                    style: AppTextStyles.body(14,
                                        color: AppColors.accent,
                                        weight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        Divider(
                          color:
                              AppColors.neutral.withOpacity(0.2),
                          height: 1,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text('Total',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    )),
                              ),
                              SizedBox(
                                width: 70,
                                child: Text(
                                  '${total.toStringAsFixed(2)}g',
                                  textAlign: TextAlign.right,
                                  style: AppTextStyles.body(14,
                                      weight: FontWeight.w600),
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                child: Text(
                                  '100%',
                                  textAlign: TextAlign.right,
                                  style: AppTextStyles.body(14,
                                      color: AppColors.accent,
                                      weight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),
          // Email section
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: AppTextStyles.body(15),
            cursorColor: AppColors.accent,
            decoration: InputDecoration(
              hintText: 'Your email address',
              hintStyle: AppTextStyles.bodyMuted(15),
              prefixIcon: const Icon(Icons.mail_outline,
                  color: AppColors.neutral, size: 20),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: AppColors.neutral.withOpacity(0.3),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                    color: AppColors.accent, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 16),
          // Send button
          Consumer<SessionProvider>(
            builder: (_, prov, __) => GestureDetector(
              onTap: _sending ? null : () => _sendEmail(prov),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: _sending
                      ? AppColors.accent.withOpacity(0.6)
                      : AppColors.accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: _sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white),
                          ),
                        )
                      : Text(
                          'Send My Formula',
                          style: AppTextStyles.body(16,
                              color: AppColors.primaryText,
                              weight: FontWeight.w500),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Skip email — go straight to goodbye
          Consumer<SessionProvider>(
            builder: (_, prov, __) => GestureDetector(
              onTap: (_sending || _skipping)
                  ? null
                  : () async {
                      final session = prov.session;
                      setState(() => _skipping = true);
                      await SessionManager.markParticipantFinished(
                        sessionId: session.sessionId,
                      );
                      if (!context.mounted) return;
                      await ensureSessionSaved(context);
                      if (!context.mounted) return;
                      Navigator.pushReplacement(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (_, __, ___) => GoodbyeScreen(
                            participantName: session.participantName,
                            perfumeName: session.perfumeName,
                          ),
                          transitionsBuilder: (_, animation, __, child) =>
                              FadeTransition(opacity: animation, child: child),
                          transitionDuration:
                              const Duration(milliseconds: 800),
                        ),
                      );
                    },
              child: Center(
                child: Text(
                  _skipping
                      ? 'Finishing…'
                      : 'Finish session without email →',
                  style: AppTextStyles.bodyMuted(13),
                ),
              ),
            ),
          ),
          // Status message
          if (_sendStatus != null) ...[
            const SizedBox(height: 14),
            Center(child: _buildStatusMessage()),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusMessage() {
    const red = Color(0xFF9E3A3A);
    TextStyle gold() => GoogleFonts.cormorantGaramond(
          fontSize: 18,
          color: AppColors.accent,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        );
    switch (_sendStatus) {
      case 'sending':
        return Text('Sending...', style: gold());
      case 'success':
        return Text(
          'Sent. Check your inbox in a minute or two',
          textAlign: TextAlign.center,
          style: gold(),
        );
      case 'slow':
        return Text(
          "Your request is saved. We'll email your formula shortly.",
          textAlign: TextAlign.center,
          style: gold(),
        );
      case 'invalid':
        return Text(
          'Please enter a valid email address.',
          style: AppTextStyles.body(14, color: red),
        );
      case 'error':
        return Text(
          _emailMessage,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(14, color: red),
        );
    }
    return const SizedBox.shrink();
  }
}
