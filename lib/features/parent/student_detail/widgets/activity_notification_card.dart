import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/layout.dart';
import '../../../../core/design/surfaces.dart';
import '../../../../core/design/tokens.dart';
import '../models/activity_notification.dart';
import '../providers/notifications_provider.dart';

class ActivityNotificationCard extends ConsumerWidget {
  const ActivityNotificationCard({
    super.key,
    required this.studentId,
    required this.item,
  });

  final String studentId;
  final ActivityNotification item;

  static (IconData, Tone) _look(BuildContext context, String? category) {
    final t = context.tokens;
    return switch (category) {
      'assignment' => (Icons.assignment_outlined, t.info),
      'grade' => (Icons.workspace_premium_outlined, t.success),
      'attendance' => (Icons.event_available_outlined, t.warning),
      'announcement' => (Icons.campaign_outlined, t.info),
      _ => (Icons.notifications_none_rounded, t.neutral),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final (icon, tone) = _look(context, item.category);
    final localRead = ref.watch(notificationLocalReadProvider(studentId));
    final isRead = item.read || localRead.contains(item.id);

    return Material(
      color: isRead ? Colors.transparent : t.selected.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isRead
            ? null
            : () => ref
                .read(notificationLocalReadProvider(studentId).notifier)
                .markRead(item.id),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ToneIcon(icon: icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: text.titleSmall),
                    if (item.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      MutedText(item.body, maxLines: 3),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _timeAgo(item.createdAt),
                      style: text.bodySmall?.copyWith(color: t.textDisabled),
                    ),
                  ],
                ),
              ),
              if (!isRead)
                Container(
                  margin: const EdgeInsets.only(left: 8, top: 6),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: t.primary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
  if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
  return '${(diff.inDays / 365).floor()}y ago';
}
