import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/session_provider.dart';
import '../theme/app_theme.dart';

/// Small "Saving... (n pending)" note, styled like the "osmi.lab" watermark.
/// Shown only once this participant's pending writes have been waiting for more
/// than [threshold]. It only counts writes for the current participant session,
/// so it never appears on the master tablet (which has no participant session).
/// Place it inside an IgnorePointer so it never blocks taps.
class SaveIndicator extends StatefulWidget {
  const SaveIndicator({super.key});

  static const threshold = Duration(seconds: 10);

  @override
  State<SaveIndicator> createState() => _SaveIndicatorState();
}

class _SaveIndicatorState extends State<SaveIndicator> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Re-evaluate once a second so the indicator appears when the threshold
    // passes even if nothing else changes.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SessionProvider>();
    final count = provider.pendingWriteCountForSession;
    final since = provider.pendingSince;
    final visible = count > 0 &&
        since != null &&
        DateTime.now().difference(since) > SaveIndicator.threshold;
    if (!visible) return const SizedBox.shrink();

    return Text(
      'Saving... ($count pending)',
      style: GoogleFonts.cormorantGaramond(
        fontSize: 13,
        color: AppColors.primaryText.withValues(alpha: 0.45),
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
      ),
    );
  }
}
