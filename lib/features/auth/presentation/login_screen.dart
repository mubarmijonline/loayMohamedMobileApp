import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/brand_loader.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/countries.dart';
import '../../../core/utils/country_phone_field.dart';
import '../../../core/utils/legal_links.dart';
import '../data/auth_repository.dart';
import 'auth_chrome.dart';
import 'auth_controller.dart';
import 'auth_motion.dart';
import 'parent_otp_screen.dart';

/// Sign in, for students and parents.
///
/// The brand wash with maths drifting through it, the Loay mark saying
/// hello, and a card that rises into place. Student / Parent slide between
/// each other; the button becomes the moving mark while it works; a wrong
/// password shakes the card.
///
/// Parents sign in the way the server says (`/auth/options`): with a code
/// sent to their phone (today, and what App Review knows) or with the
/// password the website gave them. Either kind of account may then be asked
/// for a WhatsApp code when the owner switches that on (LoginCodeScreen).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

enum _LoginMode { phone, email }

enum _RoleTab { student, parent }

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  Country _country = kDefaultCountry;
  _LoginMode _mode = _LoginMode.phone;
  _RoleTab _role = _RoleTab.student;
  bool _obscure = true;
  bool _remember = true;
  int _shakes = 0;

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _parent => _role == _RoleTab.parent;

  bool _parentPassword(SignInOptions? o) => o?.parentPassword ?? false;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) {
      setState(() => _shakes++);
      return;
    }
    final auth = ref.read(authControllerProvider.notifier);
    final options = ref.read(signInOptionsProvider).valueOrNull;

    if (_parent && !_parentPassword(options)) {
      final phone = toE164(_country.code, _phone.text);
      final res = await auth.requestParentOtp(phone: phone);
      if (!mounted) return;
      if (res == null) {
        setState(() => _shakes++);
        return;
      }
      await Navigator.of(context).push(
        _rise(
          ParentOtpScreen(
            phone: phone,
            expiresIn: res.expiresIn,
            resendAfter: res.resendAfter,
          ),
        ),
      );
      return;
    }

    final LoginChallenge? challenge;
    if (_parent) {
      challenge = await auth.parentLogin(
        phone: toE164(_country.code, _phone.text),
        password: _password.text,
      );
    } else {
      challenge = await auth.login(
        identifier: _mode == _LoginMode.phone
            ? toE164(_country.code, _phone.text)
            : _email.text.trim(),
        password: _password.text,
        rememberMe: _remember,
      );
    }
    if (!mounted) return;
    if (challenge != null) {
      await Navigator.of(context).push(
        _rise(
          LoginCodeScreen(
            challenge: challenge,
            parent: _parent,
            rememberMe: _remember,
          ),
        ),
      );
    } else if (ref.read(authControllerProvider).error != null) {
      setState(() => _shakes++);
    }
    // Signed in: the app's root opens the right home by itself.
  }

  /// The code screen rises over this one, fading in.
  Route<void> _rise(Widget page) => PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, a, __, child) {
          final curve = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curve,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
                  .animate(curve),
              child: child,
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final options = ref.watch(signInOptionsProvider).valueOrNull;
    final theme = Theme.of(context);
    final t = context.tokens;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final parentPassword = _parentPassword(options);
    final needsPassword = !_parent || parentPassword;

    return Scaffold(
      body: GestureDetector(
        // Tap anywhere outside a field to put the keyboard away: the iOS
        // number pad has no return key of its own.
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: AuthBackdrop(
          child: Stack(
            children: [
              SafeArea(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Header(parent: _parent, compact: keyboard),
                          const SizedBox(height: 20),
                          Shake(
                            trigger: _shakes,
                            child: Glass(
                              solid: true,
                              child: Form(
                                key: _form,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _RoleToggle(
                                      role: _role,
                                      onChanged: (r) {
                                        ref
                                            .read(
                                              authControllerProvider.notifier,
                                            )
                                            .clearError();
                                        setState(() => _role = r);
                                      },
                                    ),
                                    const SizedBox(height: 16),
                                    AnimatedSize(
                                      duration:
                                          const Duration(milliseconds: 320),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.topCenter,
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 320),
                                        transitionBuilder: (child, a) =>
                                            FadeTransition(
                                          opacity: a,
                                          child: SlideTransition(
                                            position: Tween(
                                              begin: Offset(
                                                _parent ? 0.08 : -0.08,
                                                0,
                                              ),
                                              end: Offset.zero,
                                            ).animate(a),
                                            child: child,
                                          ),
                                        ),
                                        layoutBuilder: (current, previous) =>
                                            Stack(
                                          alignment: Alignment.topCenter,
                                          children: [
                                            ...previous,
                                            if (current != null) current,
                                          ],
                                        ),
                                        child: KeyedSubtree(
                                          key: ValueKey(
                                            '$_role $_mode $parentPassword',
                                          ),
                                          child: _fields(
                                            context,
                                            needsPassword: needsPassword,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    MorphButton(
                                      busy: state.loading,
                                      onPressed: _submit,
                                      icon: _parent && !parentPassword
                                          ? Icons.mark_chat_unread_outlined
                                          : Icons.login_rounded,
                                      label: _parent && !parentPassword
                                          ? 'Send Verification Code'
                                          : 'Sign in',
                                    ),
                                    AnimatedSize(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      child: state.error == null
                                          ? const SizedBox(
                                              width: double.infinity,
                                            )
                                          : Padding(
                                              padding: const EdgeInsets.only(
                                                top: 14,
                                              ),
                                              child: _Note(
                                                icon:
                                                    Icons.error_outline_rounded,
                                                text: state.error!.message,
                                                tone: t.danger,
                                              ).animate().fadeIn(
                                                    duration: 220.ms,
                                                  ),
                                            ),
                                    ),
                                    if (!_parent) ...[
                                      const SizedBox(height: 12),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            "Don't have an account?",
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                              color: t.textSecondary,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(context)
                                                    .pushNamed('/register'),
                                            child: const Text('Create one'),
                                          ),
                                        ],
                                      ),
                                    ],
                                    // Both stores require the privacy policy
                                    // to be reachable before sign-in.
                                    Center(
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: t.textSecondary,
                                          textStyle: theme.textTheme.bodyMedium,
                                        ),
                                        onPressed: () => LegalLinks.open(
                                          context,
                                          LegalLinks.privacyPolicy,
                                        ),
                                        child: const Text('Privacy policy'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                              .animate()
                              .fadeIn(delay: 250.ms, duration: 500.ms)
                              .slideY(
                                begin: 0.15,
                                curve: Curves.easeOutCubic,
                                duration: 600.ms,
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // "Done" above the keyboard, for the iOS dial pad.
              if (keyboard)
                const Positioned(
                  right: 16,
                  bottom: 8,
                  child: KeyboardDonePill(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The fields for the tab and mode in view.
  Widget _fields(BuildContext context, {required bool needsPassword}) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_parent) ...[
          _ModeToggle(
            mode: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          const SizedBox(height: 16),
        ],
        if (_parent || _mode == _LoginMode.phone)
          CountryPhoneField(
            country: _country,
            controller: _phone,
            onCountryChanged: (c) => setState(() => _country = c),
            label: 'Mobile number',
            textInputAction:
                needsPassword ? TextInputAction.next : TextInputAction.done,
          )
        else
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (v) {
              final s = v?.trim() ?? '';
              if (s.isEmpty) return 'Email is required';
              if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(s)) {
                return 'Enter a valid email';
              }
              return null;
            },
          ),
        if (needsPassword) ...[
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    key: ValueKey(_obscure),
                  ),
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (v) =>
                (v ?? '').length < 6 ? 'Enter your password' : null,
          ),
        ],
        if (!_parent) ...[
          const SizedBox(height: 4),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _remember = !_remember),
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  Checkbox(
                    value: _remember,
                    onChanged: (v) => setState(() => _remember = v ?? true),
                  ),
                  const Text('Remember me'),
                ],
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 14),
          _Note(
            icon: Icons.info_outline_rounded,
            text: needsPassword
                ? 'Use the password the school sent you. You can change it '
                    'in the parent portal.'
                : 'We will send a verification code to this number if it is '
                    'linked to a student.',
            tone: t.info,
          ),
        ],
      ],
    );
  }
}

/// The Loay mark on its white card saying hello, and the greeting, which
/// turns with the tab. Smaller while the keyboard is up.
class _Header extends StatelessWidget {
  const _Header({required this.parent, required this.compact});

  final bool parent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.all(compact ? 6 : 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(compact ? 16 : 24),
            boxShadow: t.shadow2,
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 300),
            child: BrandIntro(
              size: compact ? 52 : 88,
              colors: LogoColors.light,
            ),
          ),
        ).animate().scale(
              begin: const Offset(0.7, 0.7),
              duration: 600.ms,
              curve: Curves.easeOutBack,
            ),
        const SizedBox(height: 14),
        Text(
          'Welcome back',
          textAlign: TextAlign.center,
          style: text.headlineMedium?.copyWith(
            color: t.onHero,
            fontWeight: FontWeight.w700,
          ),
        ).animate().fadeIn(delay: 100.ms, duration: 450.ms).slideY(begin: 0.3),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
                  .animate(a),
              child: c,
            ),
          ),
          child: Text(
            parent
                ? "Follow your child's homework, exams and attendance"
                : 'Sign in to keep learning with Mr. Loay',
            key: ValueKey(parent),
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
          ),
        ),
      ],
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});
  final _LoginMode mode;
  final ValueChanged<_LoginMode> onChanged;

  @override
  Widget build(BuildContext context) => PillSwitch<_LoginMode>(
        value: mode,
        onChanged: onChanged,
        options: const [
          (_LoginMode.phone, 'Mobile', Icons.phone_android_rounded),
          (_LoginMode.email, 'Email', Icons.email_outlined),
        ],
      );
}

/// Top-level Student / Parent switch, filled like the website's tabs.
class _RoleToggle extends StatelessWidget {
  const _RoleToggle({required this.role, required this.onChanged});
  final _RoleTab role;
  final ValueChanged<_RoleTab> onChanged;

  @override
  Widget build(BuildContext context) => PillSwitch<_RoleTab>(
        value: role,
        onChanged: onChanged,
        filled: true,
        options: const [
          (_RoleTab.student, 'Student', Icons.school_rounded),
          (_RoleTab.parent, 'Parent', Icons.family_restroom_rounded),
        ],
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, required this.tone});
  final IconData icon;
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tone.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tone.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: tone.fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: tone.fg),
              ),
            ),
          ],
        ),
      );
}
