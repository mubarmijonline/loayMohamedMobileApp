import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/brand_loader.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/error/error_mapper.dart';
import '../../../core/utils/countries.dart';
import '../../../core/utils/country_phone_field.dart';
import '../data/auth_repository.dart';
import 'auth_chrome.dart';
import 'auth_controller.dart';

/// A student's forgotten password, as on the website: they ask with the
/// number or email they sign in with, Mr Loay's team approves it by hand, and
/// this same screen turns into the new-password form. Closing it loses
/// nothing: asking again with the same number finds the open request.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.byEmail = false,
    this.country,
    this.typed = '',
  });

  /// What was already typed on the sign-in page.
  final bool byEmail;
  final Country? country;
  final String typed;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late bool _byEmail = widget.byEmail;
  late Country _country = widget.country ?? kDefaultCountry;
  late final _phone =
      TextEditingController(text: widget.byEmail ? '' : widget.typed);
  late final _email =
      TextEditingController(text: widget.byEmail ? widget.typed : '');
  final _new = TextEditingController();
  final _again = TextEditingController();
  PasswordRequest? _request;
  Timer? _poll;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [_phone, _email, _new, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  void _show(PasswordRequest? r) {
    _poll?.cancel();
    if (r?.status == 'pending') {
      // As often as the website's page asks.
      _poll = Timer.periodic(const Duration(seconds: 8), (_) => _check());
    }
    setState(() {
      _request = r;
      _error = null;
    });
  }

  Future<void> _check() async {
    final waiting = _request;
    if (waiting == null) return;
    try {
      final now =
          await ref.read(authRepositoryProvider).passwordRequest(waiting.token);
      if (mounted && now.status != _request?.status) _show(now);
    } catch (_) {
      // Offline for a moment: the next look will tell.
    }
  }

  Future<void> _ask() async {
    FocusScope.of(context).unfocus();
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(authRepositoryProvider).askPasswordReset(
            _byEmail ? _email.text.trim() : toE164(_country.code, _phone.text),
          );
      if (mounted) _show(r);
    } catch (e) {
      if (mounted) setState(() => _error = ErrorMapper.fromObject(e).message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await ref
        .read(authControllerProvider.notifier)
        .resetPassword(_request!.token, _new.text);
    if (!mounted) return;
    if (failure == null) {
      await Navigator.of(context)
          .pushNamedAndRemoveUntil('/home', (_) => false);
      return;
    }
    setState(() {
      _busy = false;
      _error = failure.message;
    });
    // It may have been used or run out meanwhile: show that instead.
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    final r = _request;
    final (title, subtitle) = switch (r?.status) {
      null => (
          'Forgot your password?',
          "Mr Loay's team checks every request, then you choose a new one here.",
        ),
      'pending' => (
          "We're checking it's really you",
          'Usually within a few hours during the day.',
        ),
      'approved' => (
          'Choose your new password',
          'Approved. Saving it signs you straight in.',
        ),
      'declined' => ('This request was not approved', 'You can send another.'),
      'used' => (
          'Password already changed',
          'Sign in with the password you chose.',
        ),
      _ => ('This request has expired', 'Send a new one and we will look.'),
    };
    return Scaffold(
      body: PageScroll(
        children: [
          const Align(alignment: Alignment.centerLeft, child: AppBackButton()),
          BrandHero(title: title, subtitle: subtitle, portrait: false),
          Glass(
            solid: true,
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...switch (r?.status) {
                    null => _askFields(),
                    'pending' => _waiting(r!),
                    'approved' => _newPassword(),
                    _ => _closed(r!),
                  },
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: context.tokens.danger.fg),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(String label, VoidCallback onPressed) => FilledButton(
        onPressed: _busy ? null : onPressed,
        child: _busy
            ? const SizedBox(width: 22, height: 22, child: BrandLoader())
            : Text(label),
      );

  List<Widget> _askFields() => [
        PillSwitch<bool>(
          value: _byEmail,
          onChanged: (v) => setState(() => _byEmail = v),
          options: const [
            (false, 'Mobile', Icons.phone_android_rounded),
            (true, 'Email', Icons.email_outlined),
          ],
        ),
        const SizedBox(height: 12),
        if (_byEmail)
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            onFieldSubmitted: (_) => _ask(),
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (v) =>
                RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Enter the email you sign in with',
          )
        else
          CountryPhoneField(
            country: _country,
            controller: _phone,
            onCountryChanged: (c) => setState(() => _country = c),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _ask(),
          ),
        const SizedBox(height: 16),
        _button('Send request', _ask),
      ];

  List<Widget> _waiting(PasswordRequest r) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return [
      Text(
        'Your request code',
        textAlign: TextAlign.center,
        style: text.bodyMedium?.copyWith(color: t.textSecondary),
      ),
      const SizedBox(height: 4),
      SelectableText(
        r.code,
        textAlign: TextAlign.center,
        style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 16),
      const Center(
        child: SizedBox(width: 30, height: 30, child: BrandLoader()),
      ),
      const SizedBox(height: 16),
      Text(
        'You can close the app. Come back to Forgot password with the same '
        'number or email any time, and it opens here again.',
        textAlign: TextAlign.center,
        style: text.bodyMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'Need it sooner? Contact your assistant and give them ${r.code}.',
        textAlign: TextAlign.center,
        style: text.bodyMedium?.copyWith(color: t.textSecondary),
      ),
    ];
  }

  List<Widget> _newPassword() {
    InputDecoration field(String label) => InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        );
    return [
      TextFormField(
        key: const Key('new-password'),
        controller: _new,
        obscureText: _obscure,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.newPassword],
        decoration: field('New password'),
        validator: (v) =>
            (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        key: const Key('new-password-again'),
        controller: _again,
        obscureText: _obscure,
        textInputAction: TextInputAction.done,
        decoration: field('New password again'),
        onFieldSubmitted: (_) => _save(),
        validator: (v) => v != _new.text ? 'The two do not match' : null,
      ),
      const SizedBox(height: 16),
      _button('Save and sign in', _save),
    ];
  }

  List<Widget> _closed(PasswordRequest r) => [
        if (r.status == 'declined') ...[
          Text(
            (r.reason ?? '').isEmpty
                ? 'The team could not confirm this request.'
                : r.reason!,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
        ],
        if (r.status == 'used')
          _button('Back to sign in', () => Navigator.of(context).pop())
        else
          _button('Send a new request', () => _show(null)),
      ];
}
