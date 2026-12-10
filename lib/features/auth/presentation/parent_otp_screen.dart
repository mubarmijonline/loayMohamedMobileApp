import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import 'auth_controller.dart';

/// Step 2 of parent passwordless login.
///
/// Pushed from [LoginScreen] after `requestParentOtp` succeeds. Shows a
/// 6-digit code field plus a resend countdown. On verify, the controller
/// authenticates and routes to `/parent/home`.
class ParentOtpScreen extends ConsumerStatefulWidget {
  const ParentOtpScreen({
    super.key,
    required this.phone,
    required this.expiresIn,
    required this.resendAfter,
  });

  /// E.164 phone the user just entered on the login screen.
  final String phone;

  /// Lifetime of this code in seconds (from backend).
  final int expiresIn;

  /// Seconds before the user may request a new code (from backend).
  final int resendAfter;

  @override
  ConsumerState<ParentOtpScreen> createState() => _ParentOtpScreenState();
}

class _ParentOtpScreenState extends ConsumerState<ParentOtpScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _ticker;
  int _resendIn = 0;
  int _expiresIn = 0;

  /// Why the last tap on Verify did not send anything, shown under the button.
  String? _codeHint;

  @override
  void initState() {
    super.initState();
    _resendIn = widget.resendAfter;
    _expiresIn = widget.expiresIn;
    _startTicker();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_resendIn > 0) _resendIn--;
        if (_expiresIn > 0) _expiresIn--;
      });
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      // App Review, 3 October 2026: with the box empty, Verify returned here
      // without a word — and the placeholder dots looked like a code already
      // filled in, so "the button is unresponsive". Say what is missing and
      // put the cursor where it goes.
      setState(() => _codeHint = 'Enter the 6-digit code.');
      _focus.requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    final ok = await ref.read(authControllerProvider.notifier).verifyParentOtp(
          phone: widget.phone,
          code: code,
        );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil('/parent/home', (_) => false);
    }
  }

  Future<void> _resend() async {
    final res = await ref
        .read(authControllerProvider.notifier)
        .requestParentOtp(phone: widget.phone);
    if (!mounted || res == null) return;
    setState(() {
      _resendIn = res.resendAfter;
      _expiresIn = res.expiresIn;
      _code.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Verification code sent')),
    );
  }

  String _fmt(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = context.tokens;
    final state = ref.watch(authControllerProvider);
    final canResend = _resendIn == 0;
    final expired = _expiresIn == 0;
    final problem = _codeHint ?? state.error?.message;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BrandHero(
                      title: "Verify it's you",
                      subtitle: 'We sent a 6-digit code to ${widget.phone}',
                    ),
                    const SizedBox(height: 16),
                    Glass(
                      solid: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _code,
                            focusNode: _focus,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            textAlign: TextAlign.center,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            style: theme.textTheme.headlineMedium?.copyWith(
                              letterSpacing: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              counterText: '',
                              // Words, not six dots: the dots read as a code
                              // that was already filled in.
                              hintText: '6-digit code',
                              hintStyle: theme.textTheme.titleLarge?.copyWith(
                                letterSpacing: 0,
                                color: t.textDisabled,
                              ),
                            ),
                            onChanged: (v) {
                              if (_codeHint != null) {
                                setState(() => _codeHint = null);
                              }
                              if (v.length == 6 && !state.loading) {
                                _verify();
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                expired
                                    ? Icons.error_outline_rounded
                                    : Icons.schedule_rounded,
                                size: 16,
                                color: expired ? t.danger.fg : t.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  expired
                                      ? 'Code expired, request a new one'
                                      : 'Code expires in ${_fmt(_expiresIn)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color:
                                        expired ? t.danger.fg : t.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: state.loading ? null : _verify,
                            icon: const Icon(Icons.verified_rounded),
                            label: state.loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                    ),
                                  )
                                : const Text('Verify & Continue'),
                          ),
                          if (problem != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: t.danger.bg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: t.danger.line),
                              ),
                              child: Text(
                                problem,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: t.danger.fg),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                "Didn't get the code?",
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: t.textSecondary),
                              ),
                              TextButton(
                                onPressed: (canResend && !state.loading)
                                    ? _resend
                                    : null,
                                child: Text(
                                  canResend
                                      ? 'Resend'
                                      : 'Resend in ${_fmt(_resendIn)}',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
