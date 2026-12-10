import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/countries.dart';
import '../../../core/utils/country_phone_field.dart';
import 'auth_chrome.dart';
import 'auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _parentPhone = TextEditingController();
  final _school = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  Country _country = kDefaultCountry;
  Country _parentCountry = kDefaultCountry;
  int _grade = 9;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _parentPhone.dispose();
    _school.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// The parent number must differ from the student's own.
  ///
  /// Compared on the full E.164 form, so `+20 100…` typed as `0100…` in one
  /// field and `+20100…` in the other is still caught — the backend
  /// normalises both before comparing, and would reject the pair with
  /// `parent_phone_conflict` (API_BRIEF §3, §8).
  String? _validateParentPhone(String? v) {
    final raw = (v ?? '').trim();
    if (raw.isEmpty) return 'Parent mobile is required';
    final parent = toE164(_parentCountry.code, raw);
    final student = toE164(_country.code, _phone.text);
    if (student.isNotEmpty && parent == student) {
      return 'Parent number must differ from the student number';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    final ok =
        await ref.read(authControllerProvider.notifier).createStudentUser(
              name: _name.text.trim(),
              email: _email.text.trim(),
              phone: normalizePhoneDigits(_phone.text),
              countryCode: _country.code,
              parentPhone: normalizePhoneDigits(_parentPhone.text),
              parentCountryCode: _parentCountry.code,
              school: _school.text.trim(),
              grade: _grade,
              password: _password.text,
              rememberMe: true,
            );
    if (!mounted) return;
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final t = context.tokens;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            SafeArea(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const BrandHero(
                          title: 'Create your account',
                          subtitle: 'Add your student details to get started.',
                        ),
                        const SizedBox(height: 16),
                        Glass(
                          solid: true,
                          child: Form(
                            key: _form,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _name,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Full name',
                                    prefixIcon:
                                        Icon(Icons.person_outline_rounded),
                                  ),
                                  validator: (v) => (v?.trim().length ?? 0) < 2
                                      ? 'Name must be at least 2 characters'
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                  validator: (v) {
                                    final s = v?.trim() ?? '';
                                    if (s.isEmpty) return 'Email is required';
                                    if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$')
                                        .hasMatch(s)) {
                                      return 'Enter a valid email';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                CountryPhoneField(
                                  country: _country,
                                  controller: _phone,
                                  onCountryChanged: (c) =>
                                      setState(() => _country = c),
                                  label: 'Student mobile',
                                  icon: Icons.phone_android_rounded,
                                  textInputAction: TextInputAction.next,
                                ),
                                const SizedBox(height: 14),
                                CountryPhoneField(
                                  country: _parentCountry,
                                  controller: _parentPhone,
                                  onCountryChanged: (c) =>
                                      setState(() => _parentCountry = c),
                                  label: 'Parent mobile',
                                  icon: Icons.family_restroom_rounded,
                                  textInputAction: TextInputAction.next,
                                  // API_BRIEF §3: the backend rejects a parent
                                  // phone equal to the student's with
                                  // `parent_phone_conflict`. Catch it here so the
                                  // user is not round-tripped for it.
                                  validator: _validateParentPhone,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _school,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'School',
                                    prefixIcon: Icon(Icons.school_outlined),
                                  ),
                                  validator: (v) =>
                                      (v?.trim().isNotEmpty ?? false)
                                          ? null
                                          : 'School is required',
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<int>(
                                  // Same size as the text fields around it.
                                  style: Theme.of(context).textTheme.bodyLarge,
                                  initialValue: _grade,
                                  decoration: const InputDecoration(
                                    labelText: 'Grade',
                                    prefixIcon: Icon(Icons.class_rounded),
                                  ),
                                  items: const [9, 10, 11, 12]
                                      .map(
                                        (g) => DropdownMenuItem<int>(
                                          value: g,
                                          child: Text('Grade $g'),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => _grade = v);
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _obscure,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscure
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () =>
                                          setState(() => _obscure = !_obscure),
                                    ),
                                  ),
                                  validator: (v) => (v ?? '').length < 8
                                      ? 'Password must be at least 8 characters'
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _confirm,
                                  obscureText: _obscure,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: const InputDecoration(
                                    labelText: 'Confirm password',
                                    prefixIcon: Icon(Icons.lock_reset_rounded),
                                  ),
                                  validator: (v) => v == _password.text
                                      ? null
                                      : 'Passwords do not match',
                                ),
                                const SizedBox(height: 20),
                                FilledButton.icon(
                                  onPressed: state.loading ? null : _submit,
                                  icon: const Icon(
                                    Icons.person_add_alt_1_rounded,
                                  ),
                                  label: state.loading
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.4,
                                          ),
                                        )
                                      : const Text('Create Account'),
                                ),
                                if (state.error != null) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: t.danger.bg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: t.danger.line),
                                    ),
                                    child: Text(
                                      state.error!.message,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: t.danger.fg),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.04),
                  ),
                ),
              ),
            ),
            if (keyboard)
              const Positioned(right: 16, bottom: 8, child: KeyboardDonePill()),
          ],
        ),
      ),
    );
  }
}
