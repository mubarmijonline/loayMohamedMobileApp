import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../_shared/models.dart';
import 'notifications_controller.dart';

/// Inbox, as the website's Notifications page: a hero with "Mark all as
/// read", then one glass list with unread rows tinted.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static IconData _icon(String? cat) {
    switch (cat) {
      case 'announcement':
        return Icons.campaign_rounded;
      case 'assignment_due':
        return Icons.assignment_outlined;
      case 'quiz_due':
        return Icons.fact_check_outlined;
      case 'grade_posted':
        return Icons.workspace_premium_outlined;
      case 'enrollment_update':
        return Icons.how_to_reg_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  static Tone _tone(BuildContext context, String? cat) {
    final t = context.tokens;
    switch (cat) {
      case 'assignment_due':
      case 'quiz_due':
        return t.warning;
      case 'grade_posted':
        return t.success;
      default:
        return t.info;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsControllerProvider);
    final ctrl = ref.read(notificationsControllerProvider.notifier);
    final unread = state.items.where((n) => !n.read).length;

    final body = PageScroll(
      onRefresh: ctrl.load,
      children: [
        BrandHero(
          title: 'Notifications',
          subtitle: 'Updates from your classes and teachers.',
          stat: state.items.isEmpty
              ? null
              : unread == 0
                  ? 'All read'
                  : '$unread unread',
        ),
        if (unread > 0)
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: ctrl.markAllRead,
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Mark all as read'),
            ),
          ),
        if (state.loading && state.items.isEmpty)
          const Column(
            children: [
              SkeletonBox(height: 76, radius: 16),
              SizedBox(height: 12),
              SkeletonBox(height: 76, radius: 16),
              SizedBox(height: 12),
              SkeletonBox(height: 76, radius: 16),
            ],
          )
        else if (state.items.isEmpty)
          const Glass(
            child: EmptyState(
              title: 'No notifications',
              message: "You'll see updates here.",
              icon: Icons.notifications_none_rounded,
            ),
          )
        else
          Glass(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, n) in state.items.indexed) ...[
                  if (i > 0) Divider(height: 1, color: context.tokens.border),
                  _NotificationCell(
                    item: n,
                    icon: _icon(n.category),
                    tone: _tone(context, n.category),
                    onTap: () {
                      ctrl.markRead(n.id);
                      if (n.deepLink != null && n.deepLink!.startsWith('/')) {
                        Navigator.of(context).pushNamed(n.deepLink!);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );

    // Opened on its own (the /notifications route), not as a tab.
    final standalone = ModalRoute.of(context)?.canPop ?? false;
    if (!standalone) return body;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Notifications')),
      body: body,
    );
  }
}

class _NotificationCell extends StatelessWidget {
  const _NotificationCell({
    required this.item,
    required this.icon,
    required this.tone,
    required this.onTap,
  });

  final NotificationItem item;
  final IconData icon;
  final Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Material(
      // Unread rows carry the website's selected tint.
      color: item.read ? Colors.transparent : t.selected.withValues(alpha: 0.7),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ToneIcon(icon: icon, tone: tone, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: text.titleSmall?.copyWith(
                              fontWeight:
                                  item.read ? FontWeight.w500 : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!item.read)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: t.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (item.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      MutedText(item.body, maxLines: 3),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      DateFormat.yMMMd()
                          .add_jm()
                          .format(item.createdAt.toLocal()),
                      style: text.bodySmall?.copyWith(color: t.textDisabled),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
