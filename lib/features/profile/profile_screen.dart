import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/app_spacing.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/env/app_env.dart';
import '../../core/error/failures.dart';
import '../../core/utils/countries.dart';
import '../../core/utils/country_phone_field.dart';
import '../../core/utils/legal_links.dart';
import '../auth/presentation/auth_controller.dart';
import '../auth/domain/student_user.dart';
import 'web_profile.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploading = false;

  Future<void> _pickAndUploadAvatar() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    final path = picked?.files.single.path;
    if (path == null) return;
    final file = File(path);
    final bytes = await file.length();
    if (bytes > 5 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image must be 5 MB or less.')),
      );
      return;
    }
    setState(() => _uploading = true);
    try {
      // Evict any cached version of the previous avatar so the freshly
      // uploaded image is re-fetched from the server (the server may reuse
      // the same URL after overwriting the file).
      final previous = ref.read(authControllerProvider).user?.avatarUrl;
      final resolvedPrev = AppEnv.I.resolveMediaUrl(previous);
      if (resolvedPrev != null && resolvedPrev.isNotEmpty) {
        await NetworkImage(resolvedPrev).evict();
      }
      await ref.read(authRepositoryProvider).uploadProfileImage(path);
      await ref.read(authControllerProvider.notifier).refreshMe();
      // Also evict the new URL in case it matches the old one.
      final next = ref.read(authControllerProvider).user?.avatarUrl;
      final resolvedNext = AppEnv.I.resolveMediaUrl(next);
      if (resolvedNext != null && resolvedNext.isNotEmpty) {
        await NetworkImage(resolvedNext).evict();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is AppFailure ? e.message : e.toString())),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _signOut() async {
    final t = context.tokens;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to continue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: t.danger.fg,
              foregroundColor: t.onTone,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    // What the website keeps that the app's own profile lacks: the parent's
    // name, the courses, when they joined, whether a password is set.
    final web = ref.watch(webProfileProvider).valueOrNull;
    final t = context.tokens;
    final initials = (user?.name.trim().isNotEmpty == true)
        ? user!.name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p[0])
            .join()
            .toUpperCase()
        : 'S';
    String orDash(String? v) => (v ?? '').trim().isEmpty ? 'Not set' : v!;

    final body = PageScroll(
      children: [
        _Header(
          user: user,
          initials: initials,
          uploading: _uploading,
          onPickAvatar: _pickAndUploadAvatar,
          memberSince: web?.memberSince,
          classes: web?.classes ?? const [],
        ),
        _Section(
          icon: Icons.badge_outlined,
          title: 'About you',
          action: OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed('/complete-profile'),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit'),
          ),
          children: [
            _Field(label: 'Full name', value: orDash(user?.name)),
            _Field(label: 'School', value: orDash(user?.school)),
            _Field(
              label: 'Grade',
              value: user?.grade == null ? 'Not set' : 'Grade ${user!.grade}',
            ),
          ],
        ),
        _Section(
          icon: Icons.lock_outline_rounded,
          title: 'Signing in',
          note: 'These sign you in, so changing one asks for your password.',
          children: [
            _Field(
              label: 'Mobile',
              value: orDash(user?.phone),
              onChange: () => _editPhone(context, ref, user?.phone),
            ),
            _Field(
              label: 'Email',
              value: orDash(web?.email ?? user?.email),
              onChange: () => _changeEmail(
                context,
                current: web?.email ?? user?.email ?? '',
                hasPassword: web?.hasPassword ?? user?.hasPassword ?? true,
              ),
            ),
            _Field(
              label: 'Password',
              value: (web?.hasPassword ?? user?.hasPassword ?? true)
                  ? 'Set'
                  : 'Not set yet',
              onChange: () => _changePassword(context, ref),
            ),
          ],
        ),
        if ((web?.parentPhone ?? user?.parentPhone ?? '').isNotEmpty ||
            (web?.parentName ?? '').isNotEmpty)
          _Section(
            icon: Icons.family_restroom_rounded,
            title: 'Parent contact',
            note: 'Your reports go to this number. To change it, message '
                "your teacher's team.",
            children: [
              _Field(
                label: "Parent's name",
                value: (web?.parentName ?? '').isEmpty
                    ? 'Not given'
                    : web!.parentName,
              ),
              _Field(
                label: "Parent's WhatsApp",
                value: orDash(web?.parentPhone ?? user?.parentPhone),
              ),
            ],
          ),
        Glass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.tune_rounded,
                tone: t.info,
                title: 'App settings',
                subtitle: 'Notifications and appearance',
                onTap: () => Navigator.of(context).pushNamed('/settings'),
              ),
              Divider(height: 1, color: t.border),
              _MenuTile(
                icon: Icons.privacy_tip_outlined,
                tone: t.neutral,
                title: 'Privacy policy',
                subtitle: 'What we collect and why',
                onTap: () => LegalLinks.open(context, LegalLinks.privacyPolicy),
              ),
            ],
          ),
        ),
        Glass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.logout_rounded,
                tone: t.danger,
                title: 'Sign out',
                subtitle: 'You can sign back in any time',
                destructive: true,
                onTap: _signOut,
              ),
              Divider(height: 1, color: t.border),
              // Apple 5.1.1(v) and Google Play both require deletion to be
              // reachable in-app for any account that can be created in-app.
              _MenuTile(
                icon: Icons.delete_forever_rounded,
                tone: t.danger,
                title: 'Delete account',
                subtitle: 'Permanently remove your account and data',
                destructive: true,
                onTap: () => _deleteAccount(
                  context,
                  ref,
                  hasPassword: user?.hasPassword ?? true,
                ),
              ),
            ],
          ),
        ),
        Center(
          child: Text(
            'Loay Motawie',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: t.textDisabled),
          ),
        ),
      ],
    );

    // Opened on its own (the /profile route), not as a tab.
    final standalone = ModalRoute.of(context)?.canPop ?? false;
    if (!standalone) return body;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: body,
    );
  }

  /// The website's email change: the new address and the current password,
  /// with the website's messages under the field they are about.
  Future<void> _changeEmail(
    BuildContext context, {
    required String current,
    required bool hasPassword,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EmailDialog(current: current, hasPassword: hasPassword),
    );
    if (saved != true || !mounted) return;
    ref.invalidate(webProfileProvider);
    await ref.read(authControllerProvider.notifier).refreshMe();
    if (!mounted) return;
    ScaffoldMessenger.of(this.context).showSnackBar(
      const SnackBar(content: Text('Email changed')),
    );
  }

  Future<void> _editPhone(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) async {
    final controller = TextEditingController();
    Country country = kDefaultCountry;
    // Try to seed from existing E.164 phone.
    final cur = current ?? '';
    if (cur.startsWith('+')) {
      final found = kCountries.firstWhere(
        (c) => cur.startsWith(c.code),
        orElse: () => kDefaultCountry,
      );
      country = found;
      controller.text = cur.substring(found.code.length);
    } else if (cur.isNotEmpty) {
      controller.text = normalizePhoneDigits(cur);
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setLocal) => AlertDialog(
            title: const Text('Change mobile number'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountryPhoneField(
                  country: country,
                  controller: controller,
                  onCountryChanged: (c) => setLocal(() => country = c),
                  label: 'Mobile number',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogCtx, true),
                child: const Text('Save'),
              ),
            ],
          ),
        );
      },
    );
    if (result != true) return;
    final e164 = toE164(country.code, controller.text);
    if (e164.length < 6) return;
    try {
      await ref.read(authRepositoryProvider).changePhone(e164);
      await ref.read(authControllerProvider.notifier).refreshMe();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mobile number updated')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is AppFailure ? e.message : e.toString())),
      );
    }
  }

  /// Permanent account deletion (Apple 5.1.1(v), Google Play policy).
  ///
  /// Re-authenticates with the password where the account has one. Legacy
  /// accounts from the removed Google/Apple sign-in never set a password, so
  /// they confirm by typing DELETE instead.
  ///
  /// Errors are shown inside the sheet rather than as a snackbar: a snackbar
  /// lands behind the modal, and a student who mistyped their password needs
  /// to see why nothing happened.
  Future<void> _deleteAccount(
    BuildContext context,
    WidgetRef ref, {
    required bool hasPassword,
  }) async {
    final formKey = GlobalKey<FormState>();
    final input = TextEditingController();
    bool obscure = true;
    bool busy = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.tokens.surface,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            final theme = Theme.of(sheetCtx);
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ToneIcon(
                            icon: Icons.delete_forever_rounded,
                            tone: sheetCtx.tokens.danger,
                            size: 44,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Delete account',
                                  style: theme.textTheme.titleLarge,
                                ),
                                Text(
                                  'This cannot be undone.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: sheetCtx.tokens.danger.fg,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Your account and personal data will be permanently '
                        'deleted, and you will be signed out on all your '
                        'devices.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (hasPassword)
                        TextFormField(
                          controller: input,
                          obscureText: obscure,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            labelText: 'Password',
                            helperText: 'Enter your password to confirm',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setSheet(() => obscure = !obscure),
                            ),
                          ),
                          validator: (v) =>
                              (v ?? '').isEmpty ? 'Enter your password' : null,
                        )
                      else
                        TextFormField(
                          controller: input,
                          textInputAction: TextInputAction.done,
                          textCapitalization: TextCapitalization.characters,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Type DELETE to confirm',
                            prefixIcon: Icon(Icons.warning_amber_rounded),
                          ),
                          // Only a deliberate gesture: the request always sends
                          // the literal the server expects, so case is moot.
                          validator: (v) =>
                              (v ?? '').trim().toUpperCase() == 'DELETE'
                                  ? null
                                  : 'Type DELETE to confirm',
                        ),
                      if (error != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: sheetCtx.tokens.danger.fg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.of(sheetCtx).pop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: sheetCtx.tokens.danger.fg,
                                foregroundColor: sheetCtx.tokens.onTone,
                              ),
                              onPressed: busy
                                  ? null
                                  : () async {
                                      if (!(formKey.currentState?.validate() ??
                                          false)) {
                                        return;
                                      }
                                      setSheet(() {
                                        busy = true;
                                        error = null;
                                      });
                                      try {
                                        await ref
                                            .read(
                                              authControllerProvider.notifier,
                                            )
                                            .deleteAccount(
                                              password: hasPassword
                                                  ? input.text
                                                  : null,
                                              confirmPhrase:
                                                  hasPassword ? null : 'DELETE',
                                            );
                                        // Signed out by now; the root swaps to
                                        // the login screen, which carries the
                                        // "account deleted" notice.
                                        if (sheetCtx.mounted) {
                                          Navigator.of(sheetCtx).maybePop();
                                        }
                                      } catch (e) {
                                        if (!sheetCtx.mounted) return;
                                        setSheet(() {
                                          busy = false;
                                          error = _deletionError(e);
                                        });
                                      }
                                    },
                              icon: busy
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: sheetCtx.tokens.onPrimary,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.delete_forever_rounded,
                                      size: 18,
                                    ),
                              label:
                                  Text(busy ? 'Deleting…' : 'Delete account'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    input.dispose();
  }

  /// Copy for a refused deletion.
  ///
  /// The server's `error.message` is written for end users (API_BRIEF §1), so
  /// it is shown as-is — except for a 404. Until the route in
  /// docs/mobile/BACKEND_ACCOUNT_DELETION.md is deployed the server answers
  /// with a bare "Not found", which would read as though the account were
  /// already gone.
  String _deletionError(Object e) {
    if (e is NotFoundFailure) {
      return 'Account deletion is not available yet. Please try again later '
          'or contact support.';
    }
    if (e is AppFailure) return e.message;
    return 'Something went wrong. Please try again.';
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNext = true;
    bool obscureConfirm = true;
    bool busy = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.tokens.surface,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            final theme = Theme.of(sheetCtx);
            return Padding(
              // Lift content above the keyboard.
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ToneIcon(
                            icon: Icons.lock_outline_rounded,
                            tone: sheetCtx.tokens.warning,
                            size: 44,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Change password',
                                  style: theme.textTheme.titleLarge,
                                ),
                                Text(
                                  'Pick a strong new password.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: sheetCtx.tokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: current,
                        obscureText: obscureCurrent,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Current password',
                          prefixIcon: const Icon(Icons.lock_clock_outlined),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureCurrent
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setSheet(
                              () => obscureCurrent = !obscureCurrent,
                            ),
                          ),
                        ),
                        validator: (v) => (v ?? '').isEmpty
                            ? 'Enter your current password'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: next,
                        obscureText: obscureNext,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'New password',
                          helperText: 'At least 8 characters',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureNext
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setSheet(() => obscureNext = !obscureNext),
                          ),
                        ),
                        validator: (v) => (v ?? '').length < 8
                            ? 'Password must be at least 8 characters'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: confirm,
                        obscureText: obscureConfirm,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: 'Confirm new password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setSheet(
                              () => obscureConfirm = !obscureConfirm,
                            ),
                          ),
                        ),
                        validator: (v) =>
                            v != next.text ? 'Passwords do not match' : null,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.of(sheetCtx).pop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      if (!(formKey.currentState?.validate() ??
                                          false)) {
                                        return;
                                      }
                                      setSheet(() => busy = true);
                                      try {
                                        await ref
                                            .read(authRepositoryProvider)
                                            .changePassword(
                                              currentPassword: current.text,
                                              newPassword: next.text,
                                            );
                                        if (!sheetCtx.mounted) return;
                                        Navigator.of(sheetCtx).pop();
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Password changed successfully',
                                            ),
                                          ),
                                        );
                                      } catch (e) {
                                        if (!sheetCtx.mounted) return;
                                        setSheet(() => busy = false);
                                        ScaffoldMessenger.of(sheetCtx)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              e is AppFailure
                                                  ? e.message
                                                  : e.toString(),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              icon: busy
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: sheetCtx.tokens.onPrimary,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                    ),
                              label: Text(busy ? 'Saving…' : 'Update password'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    current.dispose();
    next.dispose();
    confirm.dispose();
  }
}

/// The website's student card: the brand wash, our mark and "Student card",
/// the photo (tap the camera to change it), the name, school and grade, and
/// the email.
class _Header extends StatelessWidget {
  const _Header({
    required this.user,
    required this.initials,
    required this.uploading,
    required this.onPickAvatar,
    this.memberSince,
    this.classes = const [],
  });

  final StudentUser? user;
  final String initials;
  final bool uploading;
  final VoidCallback onPickAvatar;

  /// "Student since November 2025", from the website's profile.
  final DateTime? memberSince;

  /// The student's courses as chips that open them: (id, name).
  final List<(String, String)> classes;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    // Resolve relative paths (e.g. "/uploads/avatars/x.jpg") to an absolute
    // URL the platform image loader can fetch.
    final avatarUrl = AppEnv.I.resolveMediaUrl(user?.avatarUrl ?? '') ?? '';
    final details = [
      if ((user?.grade ?? '').toString().isNotEmpty) 'Grade ${user!.grade}',
      if ((user?.school ?? '').isNotEmpty) user!.school!,
    ].join(', ');
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: t.heroGradient),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Image.asset(
                      'assets/images/loay-logo-128.webp',
                      height: 26,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mr. Loay Motawie',
                      style: text.titleSmall?.copyWith(
                        color: t.onHero,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'Student card',
                    style: text.bodyMedium?.copyWith(color: t.onHeroMuted),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.onHeroLine,
                      border: Border.all(color: t.onHeroMuted, width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 42,
                      backgroundColor: t.onHeroLine,
                      backgroundImage:
                          avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                      child: avatarUrl.isEmpty
                          ? Text(
                              initials,
                              style: text.headlineMedium?.copyWith(
                                color: t.onHero,
                                fontWeight: FontWeight.w500,
                              ),
                            )
                          : null,
                    ),
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Material(
                      color: t.surface,
                      shape: CircleBorder(side: BorderSide(color: t.border)),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: uploading ? null : onPickAvatar,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: uploading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : Icon(
                                    Icons.camera_alt_rounded,
                                    size: 20,
                                    color: t.primary,
                                    semanticLabel: 'Change photo',
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                (user?.name ?? '').isEmpty ? '-' : user!.name,
                style: text.headlineMedium?.copyWith(color: t.onHero),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  details,
                  style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
                ),
              ],
              if ((user?.email ?? '').isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  user!.email,
                  style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
                ),
              ],
              if (memberSince != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Student since '
                  '${DateFormat('MMMM y').format(memberSince!.toLocal())}',
                  style: text.bodyMedium?.copyWith(color: t.onHeroMuted),
                ),
              ],
              if (classes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (id, name) in classes)
                      Material(
                        color: Colors.white.withValues(alpha: 0.12),
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () =>
                              Navigator.of(context).pushNamed('/subjects/$id'),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 36),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Text(
                                name,
                                style: text.labelMedium?.copyWith(
                                  color: t.onHero,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled glass section of label/value rows, as the website's profile.
class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.children,
    this.note,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? note;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ToneIcon(icon: icon, tone: t.info, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (action != null) action!,
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            MutedText(note!, maxLines: 3),
          ],
          const SizedBox(height: 8),
          for (final (i, c) in children.indexed) ...[
            if (i > 0) Divider(height: 1, color: t.border),
            c,
          ],
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.onChange});

  final String label;
  final String value;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MutedText(label),
                const SizedBox(height: 2),
                Text(value, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
          ),
          if (onChange != null)
            TextButton(onPressed: onChange, child: const Text('Change')),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.tone,
    required this.title,
    this.subtitle,
    this.destructive = false,
    required this.onTap,
  });

  final IconData icon;
  final Tone tone;
  final String title;
  final String? subtitle;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            ToneIcon(icon: icon, tone: tone, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: destructive ? t.danger.fg : t.text,
                        ),
                  ),
                  if (subtitle != null) MutedText(subtitle!),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.textDisabled),
          ],
        ),
      ),
    );
  }
}

class _EmailDialog extends ConsumerStatefulWidget {
  const _EmailDialog({required this.current, required this.hasPassword});
  final String current;
  final bool hasPassword;

  @override
  ConsumerState<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends ConsumerState<_EmailDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;
  String? _field;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _field = null;
    });
    try {
      await ref.read(webProfileRepositoryProvider).changeEmail(
            email: _email.text,
            password: _password.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on FieldError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _field = e.field;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (!widget.hasPassword) {
      return AlertDialog(
        title: const Text('Change email'),
        content: const Text(
          'Set a password first. Changing how you sign in asks for it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
        ],
      );
    }
    String? under(String f) => _field == f ? _error : null;
    final general =
        _field == null || (_field != 'email' && _field != 'password')
            ? _error
            : null;
    return AlertDialog(
      title: const Text('Change email'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (general != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.danger.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.danger.line),
                ),
                child: Text(general, style: TextStyle(color: t.danger.fg)),
              ),
              const SizedBox(height: 14),
            ],
            if (widget.current.isNotEmpty) ...[
              MutedText('Now: ${widget.current}', maxLines: 2),
              const SizedBox(height: 14),
            ],
            TextField(
              key: const Key('new-email'),
              controller: _email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'New email',
                errorText: under('email'),
                helperText: under('email') == null
                    ? 'You will sign in with this from now on.'
                    : null,
                helperMaxLines: 2,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('email-password'),
              controller: _password,
              obscureText: !_show,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _busy ? null : _save(),
              decoration: InputDecoration(
                labelText: 'Your current password',
                errorText: under('password'),
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: _show ? 'Hide password' : 'Show password',
                  onPressed: () => setState(() => _show = !_show),
                  icon: Icon(
                    _show
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Change email'),
        ),
      ],
    );
  }
}
