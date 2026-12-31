import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/language.dart';
import '../../core/logging/app_logger.dart';
import '../parent/portal/child_screen.dart';
import '../parent/portal/repository.dart';
import '../parent/portal/work_detail_screen.dart';
import 'push_service.dart';

/// Around the signed-in home, after the tour: asks to send notifications,
/// keeps their language that of the app, and opens the one that was tapped.
/// Being on screen is what says there is a page to open it on.
class NoticeGate extends ConsumerStatefulWidget {
  const NoticeGate({super.key, required this.parent, required this.child});
  final bool parent;
  final Widget child;

  @override
  ConsumerState<NoticeGate> createState() => _NoticeGateState();
}

class _NoticeGateState extends ConsumerState<NoticeGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (!mounted) return;
    _open(ref.read(tappedNoticeProvider));
    final push = ref.read(pushServiceProvider);
    try {
      await push.setLanguage(
        arabic: widget.parent && ref.read(parentArabicProvider),
      );
      if (mounted) await push.askPermission(context);
    } catch (e) {
      // Notifications are an extra: the app opens without them.
      AppLogger.I.w('Notifications not set up: $e');
    }
  }

  Future<void> _open(NoticeTap? tap) async {
    if (tap == null || !mounted) return;
    ref.read(tappedNoticeProvider.notifier).state = null;
    if (!widget.parent) {
      if (tap.route != null) Navigator.of(context).pushNamed(tap.route!);
      return;
    }
    try {
      final me = await ref.read(parentMeProvider.future);
      final child = me.children.where((c) => c.id == tap.studentId).firstOrNull;
      if (child == null || !mounted) return;
      final work = tap.workId;
      if (work == null || work.isEmpty) {
        showParentNotices(context, child);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ParentWorkDetailScreen(child: child, workId: work),
          ),
        );
      }
    } catch (e) {
      // The home is on screen and says what is wrong with the line itself.
      AppLogger.I.w('Tapped notification not opened: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tappedNoticeProvider, (_, tap) => _open(tap));
    if (widget.parent) {
      ref.listen(
        parentArabicProvider,
        (_, arabic) => ref
            .read(pushServiceProvider)
            .setLanguage(arabic: arabic)
            .catchError((Object _) {}),
      );
    }
    return widget.child;
  }
}
