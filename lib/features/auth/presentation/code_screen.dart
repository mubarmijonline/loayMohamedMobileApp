import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/brand_loader.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import 'auth_controller.dart';
import 'auth_motion.dart';

/// Enter the code: the parent's sign-in code, and the code after a password
/// when the owner has switched that on (services/login_codes on the server).
///
/// Six boxes that fill as the code is typed or pasted (or autofilled), sent
/// as soon as the sixth digit lands; a wave while it is checked; red and a
/// shake when it is wrong, green and a tick when it is right, then the app.
/// Verify stays on screen and says what is missing when tapped early (App
/// Review, 3 October 2026: an empty box that did nothing read as broken).
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({
    super.key,
    required this.destination,
    required this.expiresIn,
    required this.resendAfter,
    required this.onVerify,
    required this.onResend,
    this.title = "Verify it's you",
  });

  /// Where the code went, as the screen says it ("+20 10•••••562").
  final String destination;
  final int expiresIn;
  final int resendAfter;
  final String title;

  /// Checks the code; true when signed in. [celebrate] runs between the
  /// server's yes and the app opening, so the tick is seen.
  final Future<bool> Function(String code, Future<void> Function() celebrate)
      onVerify;

  /// Sends a new code; the new (expiresIn, resendAfter), or null.
  final Future<(int, int)?> Function() onResend;

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _ticker;
  late int _resendIn = widget.resendAfter;
  late int _resendTotal = widget.resendAfter;
  late int _expiresIn = widget.expiresIn;
  CodeState _state = CodeState.typing;
  int _shakes = 0;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_resendIn > 0) _resendIn--;
        if (_expiresIn > 0) _expiresIn--;
      });
    });
    _code.addListener(() {
      if (_hint != null && _code.text.isNotEmpty) setState(() => _hint = null);
      if (_state == CodeState.wrong && _code.text.isNotEmpty) {
        setState(() => _state = CodeState.typing);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify([String? typed]) async {
    final code = (typed ?? _code.text).trim();
    if (code.length != 6) {
      setState(() => _hint = 'Enter the 6-digit code.');
      _focus.requestFocus();
      return;
    }
    if (_state == CodeState.checking) return;
    setState(() => _state = CodeState.checking);
    final ok = await widget.onVerify(code, () async {
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() => _state = CodeState.right);
      await Future<void>.delayed(const Duration(milliseconds: 650));
    });
    if (!mounted || ok) return;
    setState(() {
      _state = CodeState.wrong;
      _shakes++;
      _hint = ref.read(authControllerProvider).error?.message ??
          'That code did not work.';
    });
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _code.clear();
    _focus.requestFocus();
  }

  Future<void> _resend() async {
    final next = await widget.onResend();
    if (!mounted) return;
    if (next == null) {
      setState(() => _hint = ref.read(authControllerProvider).error?.message);
      return;
    }
    setState(() {
      _expiresIn = next.$1;
      _resendIn = next.$2;
      _resendTotal = _resendIn;
      _state = CodeState.typing;
      _hint = null;
      _code.clear();
    });
    _focus.requestFocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('A new code is on its way')),
    );
  }

  String _clock(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final checking = _state == CodeState.checking;
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: AuthBackdrop(
          child: SafeArea(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: AppBackButton(),
                ),
                const SizedBox(height: 8),
                Center(child: _Badge(state: _state)),
                const SizedBox(height: 18),
                Text(
                  _state == CodeState.right ? "You're in" : widget.title,
                  textAlign: TextAlign.center,
                  style: text.headlineMedium?.copyWith(
                    color: t.onHero,
                    fontWeight: FontWeight.w700,
                  ),
                ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.3),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'We sent a 6-digit code to '),
                      TextSpan(
                        text: widget.destination,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
                ).animate().fadeIn(delay: 120.ms, duration: 400.ms),
                const SizedBox(height: 22),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Glass(
                      solid: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '6-digit code',
                            textAlign: TextAlign.center,
                            style: text.labelLarge
                                ?.copyWith(color: t.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Shake(
                              trigger: _shakes,
                              child: CodeBoxes(
                                controller: _code,
                                focusNode: _focus,
                                state: _state,
                                onComplete: _verify,
                              ),
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            child: _hint == null
                                ? const SizedBox(height: 14)
                                : Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      _hint!,
                                      textAlign: TextAlign.center,
                                      style: text.bodyMedium
                                          ?.copyWith(color: t.danger.fg),
                                    ).animate().fadeIn(duration: 200.ms),
                                  ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _expiresIn == 0
                                ? 'Code expired, ask for a new one'
                                : 'Code expires in ${_clock(_expiresIn)}',
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(
                              color: _expiresIn == 0
                                  ? t.danger.fg
                                  : t.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          MorphButton(
                            label: 'Verify & Continue',
                            icon: Icons.verified_user_outlined,
                            busy: checking,
                            onPressed: _state == CodeState.right
                                ? null
                                : () => _verify(),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Text(
                                "Didn't get it?",
                                style: text.bodyMedium
                                    ?.copyWith(color: t.textSecondary),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                child: _resendIn > 0
                                    ? Row(
                                        key: const ValueKey('wait'),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          CountdownRing(
                                            left: _resendIn,
                                            total: _resendTotal,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Resend soon',
                                            style: text.bodyMedium?.copyWith(
                                              color: t.textDisabled,
                                            ),
                                          ),
                                        ],
                                      )
                                    : TextButton(
                                        key: const ValueKey('resend'),
                                        onPressed: checking ? null : _resend,
                                        child: const Text('Resend code'),
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                        .animate()
                        .fadeIn(delay: 180.ms, duration: 450.ms)
                        .slideY(begin: 0.12, curve: Curves.easeOutCubic),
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

/// The round badge over the title: a message arriving while typing, the
/// Loay mark while checking, a tick when right, a cross when wrong. It
/// floats gently.
class _Badge extends StatefulWidget {
  const _Badge({required this.state});
  final CodeState state;

  @override
  State<_Badge> createState() => _BadgeState();
}

class _BadgeState extends State<_Badge> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (Widget inner, Color ring) = switch (widget.state) {
      CodeState.checking => (
          const BrandLoader(size: 46, key: ValueKey('c')),
          t.primary,
        ),
      CodeState.right => (
          Icon(
            Icons.check_rounded,
            key: const ValueKey('r'),
            size: 48,
            color: t.success.fg,
          ),
          t.success.line,
        ),
      CodeState.wrong => (
          Icon(
            Icons.close_rounded,
            key: const ValueKey('w'),
            size: 46,
            color: t.danger.fg,
          ),
          t.danger.line,
        ),
      CodeState.typing => (
          Icon(
            Icons.mark_chat_unread_rounded,
            key: const ValueKey('t'),
            size: 42,
            color: t.primary,
          ),
          Colors.white,
        ),
    };
    return AnimatedBuilder(
      animation: _float,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, math.sin(_float.value * 2 * math.pi) * 5),
        child: child,
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: ring, width: 4),
          boxShadow: t.shadow2,
        ),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (c, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
            child: c,
          ),
          child: inner,
        ),
      ),
    ).animate().scale(
          begin: const Offset(0.6, 0.6),
          duration: 500.ms,
          curve: Curves.easeOutBack,
        );
  }
}
