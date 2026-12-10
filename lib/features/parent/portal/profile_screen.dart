import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/error/failures.dart';
import '../../auth/presentation/auth_controller.dart';
import 'models.dart';
import 'repository.dart';
import 'widgets.dart';

/// What the website said was wrong, and the field it is about. The website
/// sends the field, but the shared error mapper keeps only the message, so
/// the one field a message names outright is recovered from it.
(String?, String) _problem(Object e) {
  final message = e is AppFailure ? e.message : 'This could not be saved.';
  final field = message.toLowerCase().contains('current password')
      ? 'current_password'
      : null;
  return (field, message);
}

/// The parent's profile, as the website's: details, the mobile they sign in
/// with, the password, and signing out.
class ParentProfileScreen extends ConsumerWidget {
  const ParentProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(parentMeProvider);
    return ParentPage(
      onRefresh: () async => ref.invalidate(parentMeProvider),
      children: [
        const BrandHero(
          title: 'Your profile',
          subtitle: 'Your details, mobile and password.',
          portrait: false,
        ),
        AsyncSection<ParentMe>(
          value: me,
          onRetry: () => ref.invalidate(parentMeProvider),
          builder: (m) => ResponsiveGrid(
            phone: 1,
            tablet: 2,
            children: [
              SectionCard(title: 'Your details', child: DetailsForm(me: m)),
              SectionCard(
                title: 'Change your mobile',
                child: _PhoneForm(me: m),
              ),
              const SectionCard(
                title: 'Change password',
                child: _PasswordForm(),
              ),
              Glass(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sign out'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Name, relation and email. Also the first-sign-in step, when the website
/// says details are missing.
class DetailsForm extends ConsumerStatefulWidget {
  const DetailsForm({
    super.key,
    required this.me,
    this.submitLabel,
    this.onSaved,
  });
  final ParentMe me;
  final String? submitLabel;
  final VoidCallback? onSaved;

  @override
  ConsumerState<DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<DetailsForm> {
  late final _name = TextEditingController(
    text: widget.me.name == 'Parent' ? '' : widget.me.name,
  );
  late final _email = TextEditingController(text: widget.me.email);
  late String? _relation = widget.me.relation;
  (String?, String)? _problem_;
  bool _busy = false;
  bool _done = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _problem_ = null;
      _done = false;
    });
    try {
      await ref.read(parentPortalProvider).updateDetails(
            name: _name.text.trim(),
            relation: _relation,
            email: _email.text.trim(),
          );
      ref.invalidate(parentMeProvider);
      if (!mounted) return;
      setState(() => _done = true);
      widget.onSaved?.call();
    } on Object catch (e) {
      if (mounted) setState(() => _problem_ = _problem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _err(String field) => _problem_?.$1 == field ? _problem_!.$2 : null;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          autofillHints: const [AutofillHints.name],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Your full name',
            errorText: _err('name'),
          ),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _relation,
          decoration: InputDecoration(
            labelText: "You are the child's",
            errorText: _err('relation'),
          ),
          items: const [
            DropdownMenuItem(value: 'mother', child: Text('Mother')),
            DropdownMenuItem(value: 'father', child: Text('Father')),
            DropdownMenuItem(value: 'guardian', child: Text('Guardian')),
          ],
          onChanged: (v) => setState(() => _relation = v),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: InputDecoration(
            labelText: 'Email (optional)',
            errorText: _err('email'),
          ),
        ),
        if (_problem_ != null && _problem_!.$1 == null) ...[
          const SizedBox(height: 10),
          Text(_problem_!.$2, style: TextStyle(color: t.danger.fg)),
        ],
        if (_done && widget.onSaved == null) ...[
          const SizedBox(height: 10),
          Text('Saved.', style: TextStyle(color: t.success.fg)),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: _busy || _name.text.trim().isEmpty || _relation == null
                ? null
                : _save,
            child: Text(widget.submitLabel ?? 'Save details'),
          ),
        ),
      ],
    );
  }
}

class _PhoneForm extends ConsumerStatefulWidget {
  const _PhoneForm({required this.me});
  final ParentMe me;

  @override
  ConsumerState<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends ConsumerState<_PhoneForm> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  (String?, String)? _problem_;
  bool _busy = false;
  bool _done = false;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _problem_ = null;
      _done = false;
    });
    try {
      await ref.read(parentPortalProvider).changePhone(
            phone: _phone.text.trim(),
            currentPassword: _password.text,
          );
      ref.invalidate(parentMeProvider);
      _phone.clear();
      _password.clear();
      if (mounted) setState(() => _done = true);
    } on Object catch (e) {
      if (mounted) setState(() => _problem_ = _problem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _err(String field) => _problem_?.$1 == field ? _problem_!.$2 : null;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MutedText('Mobile'),
        Text(
          widget.me.phone,
          style: Theme.of(context).textTheme.titleMedium,
          textDirection: TextDirection.ltr,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'New mobile',
            hintText: '01xxxxxxxxx',
            errorText: _err('phone'),
            helperText: 'You will sign in with the new number, and the '
                "school's messages go to it. Outside Egypt, start with your "
                'country code, e.g. +60.',
            helperMaxLines: 4,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _password,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Current password',
            errorText: _err('current_password'),
          ),
        ),
        if (_problem_ != null && _problem_!.$1 == null) ...[
          const SizedBox(height: 10),
          Text(_problem_!.$2, style: TextStyle(color: t.danger.fg)),
        ],
        if (_done) ...[
          const SizedBox(height: 10),
          Text(
            'Mobile changed. Use it next time you sign in.',
            style: TextStyle(color: t.success.fg),
          ),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: _busy || _phone.text.isEmpty || _password.text.isEmpty
                ? null
                : _save,
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }
}

class _PasswordForm extends ConsumerStatefulWidget {
  const _PasswordForm();

  @override
  ConsumerState<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends ConsumerState<_PasswordForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  (String?, String)? _problem_;
  bool _busy = false;
  bool _done = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _problem_ = null;
      _done = false;
    });
    try {
      await ref.read(parentPortalProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      _current.clear();
      _next.clear();
      if (mounted) setState(() => _done = true);
    } on Object catch (e) {
      if (mounted) setState(() => _problem_ = _problem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _err(String field) => _problem_?.$1 == field ? _problem_!.$2 : null;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _current,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Current password',
            errorText: _err('current_password'),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _next,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'New password',
            errorText: _err('new_password'),
            helperText: 'At least 6 characters.',
          ),
        ),
        if (_problem_ != null && _problem_!.$1 == null) ...[
          const SizedBox(height: 10),
          Text(_problem_!.$2, style: TextStyle(color: t.danger.fg)),
        ],
        if (_done) ...[
          const SizedBox(height: 10),
          Text('Password changed.', style: TextStyle(color: t.success.fg)),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: _busy || _current.text.isEmpty || _next.text.isEmpty
                ? null
                : _save,
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }
}
