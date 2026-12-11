import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/brand_loader.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/l10n/language.dart';
import '../auth/presentation/auth_controller.dart';

/// A parent still on the password the school sent chooses their own before
/// anything else, as on the website (the parent portal refuses every page
/// until then). The password they just signed in with is not asked again.
class ParentFirstPasswordScreen extends ConsumerStatefulWidget {
  const ParentFirstPasswordScreen({super.key});

  @override
  ConsumerState<ParentFirstPasswordScreen> createState() =>
      _ParentFirstPasswordScreenState();
}

class _ParentFirstPasswordScreenState
    extends ConsumerState<ParentFirstPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    final auth = ref.read(authControllerProvider.notifier);
    await auth.setParentPassword(
      currentPassword: auth.lastParentPassword ?? _current.text,
      newPassword: _new.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final auth = ref.read(authControllerProvider.notifier);
    final t = context.tokens;
    final knowsCurrent = auth.lastParentPassword != null;

    InputDecoration field(String label) => InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _obscure
                ? context.tr('Show password', 'إظهار كلمة السر')
                : context.tr('Hide password', 'إخفاء كلمة السر'),
            icon: Icon(
              _obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        );

    return Scaffold(
      body: PageScroll(
        children: [
          BrandHero(
            title: context.tr(
              'Choose your password',
              'اختار كلمة السر بتاعتك',
            ),
            subtitle: context.tr(
              'Replace the one the school sent you. You will use it '
                  'to sign in from now on.',
              'غيّر كلمة السر اللي اتبعتت لحضرتك، وهتدخل بالجديدة '
                  'من دلوقتي.',
            ),
            portrait: false,
          ),
          Glass(
            solid: true,
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!knowsCurrent) ...[
                    TextFormField(
                      controller: _current,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      decoration: field(
                        context.tr('Current password', 'كلمة السر الحالية'),
                      ),
                      validator: (v) => (v ?? '').isEmpty
                          ? context.tr(
                              'Enter the password the school sent',
                              'اكتب كلمة السر اللي اتبعتت لحضرتك',
                            )
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _new,
                    obscureText: _obscure,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: field(
                      context.tr('New password', 'كلمة السر الجديدة'),
                    ),
                    validator: (v) => (v ?? '').length < 6
                        ? context.tr(
                            'Use at least 6 characters',
                            'لازم تكون 6 حروف أو أرقام على الأقل',
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _again,
                    obscureText: _obscure,
                    decoration: field(
                      context.tr(
                        'New password again',
                        'اكتب كلمة السر الجديدة تاني',
                      ),
                    ),
                    onFieldSubmitted: (_) => _save(),
                    validator: (v) => v != _new.text
                        ? context.tr(
                            'The two do not match',
                            'مش زي كلمة السر اللي فوقها',
                          )
                        : null,
                  ),
                  if (state.error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      context.trMessage(state.error!.message),
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: t.danger.fg),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: state.loading ? null : _save,
                    child: state.loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: BrandLoader(),
                          )
                        : Text(context.tr('Save and continue', 'حفظ ومتابعة')),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: state.loading ? null : auth.logout,
                      child: Text(context.tr('Sign out', 'تسجيل الخروج')),
                    ),
                  ),
                ],
              ),
            ),
          ),
          MutedText(
            context.tr(
              'Keep it to yourself. The school will never ask you for it.',
              'خلّيها مع حضرتك بس. فريق مستر لؤي عمره ما هيطلبها منك.',
            ),
            maxLines: 2,
          ),
        ],
      ),
    );
  }
}
