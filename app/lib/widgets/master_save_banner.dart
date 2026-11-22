import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/session_manager.dart';

/// Red banner for the master screens: shown while any write has been waiting
/// in the queue for more than [threshold], e.g. "3 edits not saved, check wifi".
///
/// It counts the queue's pending edits across all documents (the master tablet
/// has no session id of its own) and does not depend on the participant
/// indicator. It sits in the layout above the top bar, so it never covers a
/// button and never intercepts taps; it takes no space when hidden.
class MasterSaveBanner extends StatefulWidget {
  const MasterSaveBanner({super.key});

  static const threshold = Duration(seconds: 10);

  @override
  State<MasterSaveBanner> createState() => _MasterSaveBannerState();
}

class _MasterSaveBannerState extends State<MasterSaveBanner> {
  static const _red = Color(0xFFB3261E);
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Re-check once a second so the banner appears when the threshold passes
    // even if the queue itself does not change.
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
    final writer = SessionManager.writer;
    return ListenableBuilder(
      listenable: writer,
      builder: (context, _) {
        final edits = writer.pendingEditCount;
        final since = writer.pendingSince;
        final visible = edits > 0 &&
            since != null &&
            DateTime.now().difference(since) > MasterSaveBanner.threshold;
        if (!visible) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          color: _red,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Text(
            '$edits ${edits == 1 ? 'edit' : 'edits'} not saved, check wifi',
            textAlign: TextAlign.center,
            style: GoogleFonts.jost(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      },
    );
  }
}
