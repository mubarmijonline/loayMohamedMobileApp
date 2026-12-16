import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/countries.dart';
import '../../../core/utils/country_phone_field.dart';
import '../../../core/utils/legal_links.dart';
import 'auth_chrome.dart';
import 'auth_controller.dart';
import '../data/auth_repository.dart';
import 'forgot_password_screen.dart';
import 'parent_otp_screen.dart';
import '../../../core/design/brand_loader.dart';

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

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;

    final auth = ref.read(authControllerProvider.notifier);
    final parentPassword = (ref.read(signInOptionsProvider).valueOrNull ??
            SignInOptions.ofThisPhone)
        .parentPassword;

    if (_role == _RoleTab.parent && !parentPassword) {
      final phone = toE164(_country.code, _phone.text);
      final res = await ref
          .read(authControllerProvider.notifier)
          .requestParentOtp(phone: phone);
      if (!mounted || res == null) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ParentOtpScreen(
            phone: phone,
            expiresIn: res.expiresIn,
            resendAfter: res.resendAfter,
          ),
        ),
      );
      return;
    }

    final parent = _role == _RoleTab.parent;
    final LoginChallenge? challenge;
    if (parent) {
      // Phone and the website's parent password, when the server says
      // parents sign in that way (`/auth/options`; off today).
      challenge = await auth.parentLogin(
        phone: toE164(_country.code, _phone.text),
        password: _password.text,
      );
    } else {
      final identifier = _mode == _LoginMode.phone
          ? toE164(_country.code, _phone.text)
          : _email.text.trim();
      challenge = await auth.login(
        identifier: identifier,
        password: _password.text,
        rememberMe: _remember,
      );
    }
    if (!mounted) return;
    final code = challenge;
    if (code != null) {
      // The WhatsApp code after the password, when switched on (off today).
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LoginCodeScreen(
            challenge: code,
            parent: parent,
            rememberMe: _remember,
          ),
        ),
      );
      return;
    }
    if (ref.read(authControllerProvider).status == AuthStatus.authenticated) {
      // The root opens the right page: home, or a parent's first-password
      // screen.
      Navigator.of(context).pushNamedAndRemoveUntil(
        parent ? Navigator.defaultRouteName : '/home',
        (_) => false,
      );
    }
  }

  void _forgot() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ForgotPasswordScreen(
          byEmail: _mode == _LoginMode.email,
          country: _country,
          typed: _mode == _LoginMode.email ? _email.text : _phone.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final t = context.tokens;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final parent = _role == _RoleTab.parent;
    // Parents sign in with the website's password or by a code, as the server
    // says for this kind of phone.
    final options = ref.watch(signInOptionsProvider).valueOrNull ??
        SignInOptions.ofThisPhone;
    final needsPassword = !parent || options.parentPassword;
    return Scaffold(
      body: GestureDetector(
        // Tap anywhere outside a field to put the keyboard away: the iOS
        // number pad has no return key of its own.
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            SafeArea(
              // At least the screen's height, so the page sits in the
              // middle when it is shorter (it sat at the top on an iPhone,
              // the room left under it); it still scrolls when taller.
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight - 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // One card: the logo and Mr. Loay's name above the
                            // welcome (they were two blocks).
                            BrandHero(
                              leading: const AuthHeroBrand(),
                              title: 'Welcome back',
                              subtitle: parent
                                  ? 'Parent portal'
                                  : 'Sign in to continue learning',
                            ),
                            const SizedBox(height: 12),
                            Glass(
                              solid: true,
                              // Tight enough that sign-in fits an iPhone 13 Pro.
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                              child: Form(
                                key: _form,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _RoleToggle(
                                      role: _role,
                                      onChanged: (r) {
                                        // Fresh settings for the parent's form
                                        // (the app may have opened offline).
                                        if (r == _RoleTab.parent) {
                                          ref.invalidate(signInOptionsProvider);
                                        }
                                        setState(() => _role = r);
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    if (!parent) ...[
                                      _ModeToggle(
                                        mode: _mode,
                                        onChanged: (m) =>
                                            setState(() => _mode = m),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    if (parent || _mode == _LoginMode.phone)
                                      CountryPhoneField(
                                        country: _country,
                                        controller: _phone,
                                        onCountryChanged: (c) =>
                                            setState(() => _country = c),
                                        label: 'Mobile number',
                                        textInputAction: TextInputAction.next,
                                      )
                                    else
                                      TextFormField(
                                        controller: _email,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.email,
                                        ],
                                        decoration: const InputDecoration(
                                          labelText: 'Email',
                                          prefixIcon:
                                              Icon(Icons.email_outlined),
                                        ),
                                        validator: (v) {
                                          final s = v?.trim() ?? '';
                                          if (s.isEmpty) {
                                            return 'Email is required';
                                          }
                                          if (!RegExp(
                                            r'^[\w.+-]+@[\w-]+\.[\w.-]+$',
                                          ).hasMatch(s)) {
                                            return 'Enter a valid email';
                                          }
                                          return null;
                                        },
                                      ),
                                    if (needsPassword) ...[
                                      const SizedBox(height: 12),
                                      TextFormField(
                                        controller: _password,
                                        obscureText: _obscure,
                                        textInputAction: TextInputAction.done,
                                        autofillHints: const [
                                          AutofillHints.password,
                                        ],
                                        onFieldSubmitted: (_) => _submit(),
                                        decoration: InputDecoration(
                                          labelText: 'Password',
                                          prefixIcon:
                                              const Icon(Icons.lock_outline),
                                          suffixIcon: IconButton(
                                            tooltip: _obscure
                                                ? 'Show password'
                                                : 'Hide password',
                                            icon: Icon(
                                              _obscure
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                      .visibility_off_outlined,
                                            ),
                                            onPressed: () => setState(
                                              () => _obscure = !_obscure,
                                            ),
                                          ),
                                        ),
                                        validator: (v) => (v ?? '').length < 6
                                            ? 'Enter your password'
                                            : null,
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        alignment: WrapAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          InkWell(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            onTap: () => setState(
                                              () => _remember = !_remember,
                                            ),
                                            child: SizedBox(
                                              height: 44,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Checkbox(
                                                    value: _remember,
                                                    onChanged: (v) => setState(
                                                      () =>
                                                          _remember = v ?? true,
                                                    ),
                                                  ),
                                                  const Text('Remember me'),
                                                ],
                                              ),
                                            ),
                                          ),
                                          // Parents get theirs from their
                                          // child's assistant.
                                          if (!parent)
                                            TextButton(
                                              onPressed: _forgot,
                                              child: const Text(
                                                'Forgot password?',
                                              ),
                                            ),
                                        ],
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 12),
                                      _Note(
                                        icon: Icons.info_outline_rounded,
                                        text:
                                            'We will send a verification code to '
                                            'this number if it is linked to a '
                                            'student.',
                                        tone: t.info,
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: state.loading ? null : _submit,
                                      icon: Icon(
                                        !needsPassword
                                            ? Icons.sms_outlined
                                            : Icons.login_rounded,
                                      ),
                                      label: state.loading
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: BrandLoader(),
                                            )
                                          : Text(
                                              !needsPassword
                                                  ? 'Send Verification Code'
                                                  : 'Sign in',
                                            ),
                                    ),
                                    if (state.error != null) ...[
                                      const SizedBox(height: 10),
                                      _Note(
                                        icon: Icons.error_outline_rounded,
                                        text: state.error!.message,
                                        tone: t.danger,
                                      ),
                                    ],
                                    if (!parent) ...[
                                      const SizedBox(height: 2),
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
                                    // Both stores require the privacy policy to be
                                    // reachable before sign-in, for students and parents.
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
                          ],
                        )
                            .animate()
                            .fadeIn(duration: 350.ms)
                            .slideY(begin: 0.04),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // "Done" above the keyboard, for the iOS dial pad. The Scaffold
            // already lifts its body clear of the keyboard, so this Stack ends
            // at the keyboard's top edge; adding the inset again floated the
            // pill a whole keyboard higher, over the Parent tab.
            if (keyboard)
              const Positioned(right: 16, bottom: 8, child: KeyboardDonePill()),
          ],
        ),
      ),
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
