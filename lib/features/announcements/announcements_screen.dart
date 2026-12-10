import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../providers.dart';

/// Announcements from the teacher, newest first, one glass card each.
class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(announcementsProvider('global'));
    final text = Theme.of(context).textTheme;
    final items = list.valueOrNull;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        onRefresh: () async =>
            ref.refresh(announcementsProvider('global').future),
        children: [
          BrandHero(
            title: 'Announcements',
            subtitle: 'News from your teacher.',
            stat: items == null || items.isEmpty
                ? null
                : '${items.length} '
                    '${items.length == 1 ? 'announcement' : 'announcements'}',
          ),
          ...list.when(
            loading: () => const [
              SkeletonBox(height: 120, radius: 16),
              SkeletonBox(height: 120, radius: 16),
            ],
            error: (e, _) => [
              Glass(
                child: ErrorStateView(
                  message: e is AppFailure ? e.message : e.toString(),
                  onRetry: () =>
                      ref.invalidate(announcementsProvider('global')),
                ),
              ),
            ],
            data: (items) => items.isEmpty
                ? const [
                    Glass(
                      child: EmptyState(
                        title: 'No announcements',
                        message: "You're all caught up.",
                        icon: Icons.campaign_outlined,
                      ),
                    ),
                  ]
                : [
                    for (final a in items)
                      Glass(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ToneIcon(
                                  icon: Icons.campaign_rounded,
                                  tone: context.tokens.info,
                                  size: 44,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(a.title, style: text.titleSmall),
                                      MutedText(
                                        DateFormat.yMMMd()
                                            .add_jm()
                                            .format(a.publishedAt.toLocal()),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(a.body, style: text.bodyLarge),
                          ],
                        ),
                      ),
                  ],
          ),
        ],
      ),
    );
  }
}
