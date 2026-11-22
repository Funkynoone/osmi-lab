import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../screens/master/master_home_screen.dart';
import '../theme/app_theme.dart';

class MasterPinDialog extends StatefulWidget {
  const MasterPinDialog({super.key});

  @override
  State<MasterPinDialog> createState() => _MasterPinDialogState();
}

class _MasterPinDialogState extends State<MasterPinDialog>
    with SingleTickerProviderStateMixin {
  static const _correctPin = '1234';

  final _controller = TextEditingController();
  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnim;

  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -10), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -10, end: 10), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10, end: -8), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -8, end: 8), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8, end: 0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() => _wrong = false);
    if (value.length == 4) {
      if (value == _correctPin) {
        _controller.clear();
        Navigator.of(context).pop();
        Navigator.of(context).push(PageRouteBuilder(
          pageBuilder: (_, __, ___) => const MasterHomeScreen(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 500),
        ));
      } else {
        setState(() => _wrong = true);
        _shakeController.forward(from: 0).then((_) {
          _controller.clear();
          setState(() => _wrong = false);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Center(
        child: Container(
          width: 260,
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 40),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F0E8),
            borderRadius: BorderRadius.circular(16),
          ),
          child: AnimatedBuilder(
            animation: _shakeAnim,
            builder: (context, child) => Transform.translate(
              offset: Offset(_shakeAnim.value, 0),
              child: child,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _controller,
                  onChanged: _onChanged,
                  obscureText: true,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  autofocus: true,
                  style: GoogleFonts.cormorantGaramond(
                    fontSize: 32,
                    color: AppColors.primaryText,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 12,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '••••',
                    hintStyle: GoogleFonts.cormorantGaramond(
                      fontSize: 24,
                      color: AppColors.neutral.withValues(alpha: 0.4),
                      letterSpacing: 12,
                    ),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: _wrong
                            ? Colors.red.shade300
                            : AppColors.accent,
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: _wrong
                            ? Colors.red.shade400
                            : AppColors.accent,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
