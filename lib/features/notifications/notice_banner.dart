import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/l10n/language.dart';
import '../../core/logging/app_logger.dart';
import 'push_service.dart';

/// Under the welcome on a home page while this phone may not show our
/// notifications: turn them on, be asked again in a few days, or not be asked
/// again (owner, 2026-12-31). Nothing otherwise.
class NoticeBanner extends ConsumerStatefulWidget {
  const NoticeBanner({super.key, required this.parent});
  final bool parent;

  @override
  ConsumerState<NoticeBanner> createState() => _NoticeBannerState();
}

class _NoticeBannerState extends ConsumerState<NoticeBanner> {
  late final AppLifecycleListener _life;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    // Also when the app is come back to: permission may have been given in
    // the phone's own settings, or the few days may be over.
    _life = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final ask = await ref.read(pushServiceProvider).shouldAsk();
    if (mounted && ask != _show) setState(() => _show = ask);
  }

  Future<void> _answer({bool turnOn = false, bool never = false}) async {
    setState(() => _show = false);
    final push = ref.read(pushServiceProvider);
    try {
      // Kept first: someone who then says no to the phone's own question is
      // asked again later, not on the next launch.
      await push.answered(never: never);
      if (turnOn) await push.turnOn();
    } catch (e) {
      AppLogger.I.w('Notifications not turned on: $e');
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _show
            ? Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _card(context),
              )
            : const SizedBox(width: double.infinity),
      );

  Widget _card(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    // Small, so the three answers sit on one line; still 48 high to touch.
    final label = text.labelLarge?.copyWith(fontSize: 13.5);
    final quiet = TextButton.styleFrom(
      foregroundColor: t.textSecondary,
      textStyle: label,
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    return Glass(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.notifications_active_outlined, color: t.info.fg),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'Notifications are off',
                        'الإشعارات مقفولة',
                      ),
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.parent
                          ? context.tr(
                              'Turn them on to know when a grade is out, and '
                                  'about homework and exams.',
                              'شغّلها علشان حضرتك تعرف لما درجة تطلع، '
                                  'وأخبار الواجبات والامتحانات.',
                            )
                          : 'Turn them on to know when a grade is out and '
                              'when new work is set.',
                      style: text.bodySmall?.copyWith(color: t.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  textStyle: label,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => _answer(turnOn: true),
                child: Text(context.tr('Turn on', 'تشغيل')),
              ),
              TextButton(
                style: quiet,
                onPressed: _answer,
                child: Text(context.tr('Ask me later', 'فكّرني بعدين')),
              ),
              TextButton(
                style: quiet,
                onPressed: () => _answer(never: true),
                child: Text(
                  context.tr("Don't ask again", 'ما تسألنيش تاني'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The switch for this phone: in a student's Settings and a parent's profile.
class NoticeSwitch extends ConsumerStatefulWidget {
  const NoticeSwitch({super.key});

  @override
  ConsumerState<NoticeSwitch> createState() => _NoticeSwitchState();
}

class _NoticeSwitchState extends ConsumerState<NoticeSwitch> {
  late final AppLifecycleListener _life;

  /// What the switch was just moved to; null reads it from the phone.
  bool? _on;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () => setState(() => _on = null));
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final push = ref.read(pushServiceProvider);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(context.tr('Push notifications', 'إشعارات الموبايل')),
      subtitle: Text(
        context.tr(
          'Announcements, homework, exams and grades.',
          'الإعلانات والواجبات والامتحانات والدرجات.',
        ),
      ),
      value: _on ?? push.isOn,
      onChanged: (on) async {
        var now = push.isOn;
        try {
          if (on) {
            now = await push.turnOn();
          } else {
            await push.turnOff();
            now = false;
          }
        } catch (e) {
          AppLogger.I.w('Notifications switch: $e');
        }
        if (mounted) setState(() => _on = now);
      },
    );
  }
}
