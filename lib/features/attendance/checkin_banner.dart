import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/tokens.dart';
import 'checkin.dart';

/// "Check in to <lesson>" while a lesson in one of the student's courses is
/// taking attendance; "You're checked in to <lesson>" once done; nothing
/// otherwise. As the website's class page: it asks again every 30 seconds,
/// and checking in still needs the code from the teacher's screen.
class CheckinBanner extends ConsumerStatefulWidget {
  const CheckinBanner({super.key, this.classId});

  /// Only this course's lesson (a course page); every course when null (Home).
  final String? classId;

  @override
  ConsumerState<CheckinBanner> createState() => _CheckinBannerState();
}

class _CheckinBannerState extends ConsumerState<CheckinBanner> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(
      const Duration(seconds: 30),
      (_) => ref.invalidate(openCheckinsProvider),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// Straight to the camera: the QR is on the teacher's screen right now.
  /// The scanner offers typing the code instead.
  Future<void> _open(OpenCheckin lesson) async {
    await Navigator.of(context).pushNamed('/scan');
    if (mounted) ref.invalidate(openCheckinsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(openCheckinsProvider).valueOrNull ?? const [];
    final shown = widget.classId == null
        ? rows
        : rows.where((r) => r.classId == widget.classId).toList();
    // Opens up between the cards instead of appearing among them.
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: shown.isEmpty
          ? const SizedBox(width: double.infinity)
          : Column(
              children: [
                for (final (i, lesson) in shown.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _BannerButton(
                    lesson: lesson,
                    onTap: lesson.checkedIn ? null : () => _open(lesson),
                  ),
                ],
              ],
            ),
    );
  }
}

class _BannerButton extends StatelessWidget {
  const _BannerButton({required this.lesson, this.onTap});
  final OpenCheckin lesson;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final done = lesson.checkedIn;
    final text = Theme.of(context).textTheme;
    final fg = done ? t.success.fg : t.onHero;
    return Semantics(
      button: !done,
      label: done
          ? "You're checked in to ${lesson.title}"
          : 'Check in to ${lesson.title}',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              gradient: done ? null : t.heroGradient,
              color: done ? t.success.bg : null,
              borderRadius: BorderRadius.circular(999),
              border: done ? Border.all(color: t.success.line) : null,
              boxShadow: done ? null : t.shadow2,
            ),
            child: Row(
              children: [
                Icon(
                  done ? Icons.task_alt_rounded : Icons.qr_code_scanner_rounded,
                  color: fg,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        done
                            ? "You're checked in to ${lesson.title}"
                            : 'Check in to ${lesson.title}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (lesson.className.isNotEmpty || !done)
                        Text(
                          done
                              ? lesson.className
                              : [
                                  if (lesson.className.isNotEmpty)
                                    lesson.className,
                                  "Scan the QR on your teacher's screen",
                                ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: done ? t.success.fg : t.onHeroMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!done) Icon(Icons.chevron_right_rounded, color: fg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
