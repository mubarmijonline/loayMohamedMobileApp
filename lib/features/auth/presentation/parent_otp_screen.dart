import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import 'auth_controller.dart';
import 'code_screen.dart';

/// Step 2 of the parent's sign-in by code: the code sent to their phone.
/// App Review signs in here with its fixed code, so this flow stays as it
/// is; only the screen is the new [CodeScreen].
class ParentOtpScreen extends ConsumerWidget {
  const ParentOtpScreen({
    super.key,
    required this.phone,
    required this.expiresIn,
    required this.resendAfter,
  });

  /// E.164 phone the user just entered on the login screen.
  final String phone;
  final int expiresIn;
  final int resendAfter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.read(authControllerProvider.notifier);
    return CodeScreen(
      destination: phone,
      expiresIn: expiresIn,
      resendAfter: resendAfter,
      onVerify: (code, celebrate) => auth.verifyParentOtp(
        phone: phone,
        code: code,
        celebrate: celebrate,
      ),
      onResend: () async {
        final res = await auth.requestParentOtp(phone: phone);
        return res == null ? null : (res.expiresIn, res.resendAfter);
      },
    );
  }
}

/// The code after a password (services/login_codes), for a student or a
/// parent.
class LoginCodeScreen extends ConsumerStatefulWidget {
  const LoginCodeScreen({
    super.key,
    required this.challenge,
    required this.parent,
    this.rememberMe = true,
  });

  final LoginChallenge challenge;
  final bool parent;
  final bool rememberMe;

  @override
  ConsumerState<LoginCodeScreen> createState() => _LoginCodeScreenState();
}

class _LoginCodeScreenState extends ConsumerState<LoginCodeScreen> {
  late LoginChallenge _challenge = widget.challenge;

  @override
  Widget build(BuildContext context) {
    final auth = ref.read(authControllerProvider.notifier);
    return CodeScreen(
      destination: _challenge.channel == 'whatsapp'
          ? 'WhatsApp on ${_challenge.phoneHint}'
          : _challenge.phoneHint,
      expiresIn: _challenge.expiresIn,
      resendAfter: _challenge.resendAfter,
      onVerify: (code, celebrate) => auth.verifyLoginCode(
        challenge: _challenge.id,
        code: code,
        parent: widget.parent,
        rememberMe: widget.rememberMe,
        celebrate: celebrate,
      ),
      onResend: () async {
        final next = await auth.resendLoginCode(_challenge.id);
        if (next == null) return null;
        setState(() => _challenge = next);
        return (next.expiresIn, next.resendAfter);
      },
    );
  }
}
