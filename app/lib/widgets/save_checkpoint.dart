import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../utils/session_manager.dart';

/// Call before leaving a screen. Tries to flush any pending writes (up to
/// ~8 seconds). If something is still unsaved, asks the participant whether to
/// retry or continue anyway; continuing leaves the queue running in the
/// background.
Future<void> ensureSessionSaved(BuildContext context) async {
  while (true) {
    final saved = await SessionManager.flushPending().timeout(
      const Duration(seconds: 8),
      onTimeout: () => false,
    );
    if (saved) return;
    if (!context.mounted) return;
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Some answers have not been saved yet',
          style: GoogleFonts.cormorantGaramond(
            fontSize: 22,
            color: AppColors.primaryText,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Continue anyway',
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
    if (retry != true) return;
  }
}
