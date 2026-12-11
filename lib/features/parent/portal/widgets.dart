import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/components.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/error/failures.dart';
import 'models.dart';
import 'repository.dart';

/// Pieces the parent pages share, worded as the website's parent portal.

String fmtNum(num n) =>
    n == n.roundToDouble() ? n.round().toString() : n.toStringAsFixed(1);

String parentDate(DateTime? d, {bool withDay = false}) {
  if (d == null) return '';
  final local = d.toLocal();
  return DateFormat(withDay ? 'EEE d MMM' : 'd MMM y').format(local);
}

/// The website's percent tones: 75 and over good, 50 and over amber.
Tone percentTone(BuildContext context, num? p) {
  final t = context.tokens;
  if (p == null) return t.neutral;
  if (p >= 75) return t.success;
  if (p >= 50) return t.warning;
  return t.danger;
}

/// A pushed parent page: glass back button, hero, scrolling sections.
class ParentPage extends StatelessWidget {
  const ParentPage({
    super.key,
    required this.children,
    this.onRefresh,
    this.actions,
    this.appBar,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final List<Widget>? actions;

  /// In place of the back-button bar, when the page is the parent's home.
  final PreferredSizeWidget? appBar;

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: appBar ??
            AppBar(
              leading: const AppBackButton(onDark: false),
              leadingWidth: 64,
              actions: actions,
            ),
        body: PageScroll(onRefresh: onRefresh, children: children),
      );
}

/// Loading, error and data for one section, the same way everywhere.
class AsyncSection<T> extends StatelessWidget {
  const AsyncSection({
    super.key,
    required this.value,
    required this.builder,
    required this.onRetry,
    this.skeleton = 220,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final double skeleton;

  @override
  Widget build(BuildContext context) => value.when(
        data: builder,
        loading: () => SkeletonBox(height: skeleton, radius: 16),
        error: (e, _) => Glass(
          child: ErrorStateView(
            message: e is AppFailure ? e.message : 'This could not be loaded.',
            onRetry: onRetry,
          ),
        ),
      );
}

/// The work's states as parents read them (website `StatePills`).
class StatePills extends StatelessWidget {
  const StatePills({super.key, required this.row});
  final WorkRow row;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = row.states;
    final pills = <(String, Tone)>[
      if (s.contains('overdue')) ('Not handed in', t.danger),
      if (s.contains('pending')) ('Not due yet', t.neutral),
      if (s.contains('submitted') && !s.contains('graded'))
        (row.beingMarked ? 'Being marked' : 'Handed in', t.info),
      if (s.contains('late')) ('Late', t.warning),
      if (s.contains('graded')) ('Marked', t.success),
      if (s.contains('cheated'))
        (
          row.cheatRole == 'copied'
              ? 'Cheated: copied from a classmate'
              : row.cheatRole == 'gave answers'
                  ? 'Cheated: gave answers to a classmate'
                  : 'Cheated',
          t.danger,
        ),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (label, tone) in pills)
          ToneChip(label: label, tone: tone, outlined: false),
      ],
    );
  }
}

/// A fact: label, big number with its unit, an optional bar and a foot.
class FactTile extends StatelessWidget {
  const FactTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.progress,
    this.foot,
    this.onTap,
  });

  final String label;
  final String value;
  final String? unit;
  final num? progress;
  final Widget? foot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Glass(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.labelLarge?.copyWith(color: t.textSecondary),
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: text.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (unit != null)
                  TextSpan(
                    text: unit,
                    style: text.titleSmall?.copyWith(color: t.textSecondary),
                  ),
              ],
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ProgressBar(
              value: (progress! / 100).clamp(0, 1).toDouble(),
              color: percentTone(context, progress).fg,
            ),
          ],
          if (foot != null) ...[const SizedBox(height: 10), foot!],
        ],
      ),
    );
  }
}

/// The mark as a ring, with "17 / 20" under it.
class MarkRing extends StatelessWidget {
  const MarkRing({super.key, required this.score, this.size = 92});
  final Score score;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScoreRing(
            percent: (score.percent ?? 0).toDouble(),
            size: size,
            stroke: size / 14,
            color: percentTone(context, score.percent).fg,
          ),
          const SizedBox(height: 6),
          Text(
            '${fmtNum(score.grade)} / '
            '${score.max == null ? '-' : fmtNum(score.max!)}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: context.tokens.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
}

/// Compared with the class: average, rank, highest, and the spread in 10%
/// bands with the child's band marked (milestone 49).
class ComparisonCard extends StatelessWidget {
  const ComparisonCard({
    super.key,
    required this.comparison,
    required this.firstName,
  });
  final Comparison comparison;
  final String firstName;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final c = comparison;
    final facts = <(String, String)>[
      if (c.average != null) ('Class average', '${fmtNum(c.average!)}%'),
      if (c.rankPosition != null && c.rankOf != null)
        ('Rank', '${c.rankPosition} of ${c.rankOf}'),
      if (c.highest != null) ('Highest mark', '${fmtNum(c.highest!)}%'),
    ];
    final top = c.bands.isEmpty
        ? 1
        : c.bands.reduce((a, b) => a > b ? a : b).clamp(1, 1 << 30);
    return SectionCard(
      title: 'Compared with the class',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (facts.isNotEmpty)
            Row(
              children: [
                for (final (label, value) in facts)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MutedText(label),
                        Text(
                          value,
                          style: text.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          if (c.bands.isNotEmpty) ...[
            const SizedBox(height: 16),
            const MutedText('How the class did'),
            const SizedBox(height: 8),
            Semantics(
              label: [
                for (final (i, n) in c.bands.indexed)
                  '${i * 10}-${i * 10 + 9}%: $n',
              ].join(', '),
              child: SizedBox(
                height: 84,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, n) in c.bands.indexed) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: FractionallySizedBox(
                          heightFactor: (n / top).clamp(0.05, 1).toDouble(),
                          alignment: Alignment.bottomCenter,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: i == c.childBand ? t.primary : t.surface2,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                                bottom: Radius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const MutedText('0%'),
                const Spacer(),
                if (c.childBand != null)
                  Text(
                    firstName,
                    style: text.labelMedium?.copyWith(color: t.primary),
                  ),
                const Spacer(),
                const MutedText('100%'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Exam marks over time: a bar per exam, its percent above it.
class TrendBars extends StatelessWidget {
  const TrendBars({super.key, required this.points});
  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final shown =
        points.length > 10 ? points.sublist(points.length - 10) : points;
    return SizedBox(
      height: 132,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, p) in shown.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Tooltip(
                message: '${p.title}: ${fmtNum(p.percent)}%',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      fmtNum(p.percent),
                      style: text.labelSmall?.copyWith(color: t.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 96 * (p.percent / 100).clamp(0.05, 1),
                      decoration: BoxDecoration(
                        color: percentTone(context, p.percent).fg.withValues(
                              alpha: i == shown.length - 1 ? 1 : 0.6,
                            ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Downloads a website PDF with the token and hands it to the phone's
/// viewer. Shows a short message instead when it cannot.
Future<void> openPortalPdf(
  BuildContext context,
  WidgetRef ref,
  String url,
  String title, {
  String? classId,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(SnackBar(content: Text('Opening $title…')));
  try {
    final bytes =
        await ref.read(parentPortalProvider).file(url, classId: classId);
    final dir = await getTemporaryDirectory();
    final safe = title.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim();
    final file = File(
      '${dir.path}/${safe.isEmpty ? 'document' : safe}.pdf',
    );
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(file.path);
    messenger.hideCurrentSnackBar();
    if (result.type != ResultType.done) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No app on this phone can open a PDF.')),
      );
    }
  } on Object catch (e) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          e is AppFailure ? e.message : 'This file could not be opened.',
        ),
      ),
    );
  }
}

/// The four reports a parent can make, each built when it is opened
/// (website `ReportsList`).
class ReportsCard extends ConsumerWidget {
  const ReportsCard({super.key, required this.childId, this.classId});
  final String childId;
  final String? classId;

  static const _reports = [
    (
      'full',
      'Full report',
      'Assignments, exams, attendance and videos on one PDF',
      Icons.summarize_outlined,
    ),
    (
      'assignments',
      'Assignments report',
      'Every one so far, with marks and dates',
      Icons.assessment_outlined,
    ),
    (
      'exams',
      'Exams report',
      'Every one so far, with marks and dates',
      Icons.assessment_outlined,
    ),
    (
      'attendance',
      'Attendance report',
      'Every session, with dates and absences',
      Icons.event_available_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final repo = ref.read(parentPortalProvider);
    return SectionCard(
      title: 'Reports',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const MutedText(
            'Made the moment you open them, from the published marks.',
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            gap: 10,
            children: [
              for (final (kind, title, hint, icon) in _reports)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => openPortalPdf(
                      context,
                      ref,
                      repo.reportUrl(childId, kind),
                      title,
                      classId: classId,
                    ),
                    child: Ink(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: kind == 'full' ? t.selected : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: kind == 'full' ? t.primary : t.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          ToneIcon(icon: icon, tone: t.info, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                MutedText(hint, maxLines: 2),
                              ],
                            ),
                          ),
                          Icon(Icons.open_in_new_rounded, color: t.primary),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Missed homework in a row: first on the page until handed in again.
class MissedStreakBanner extends StatelessWidget {
  const MissedStreakBanner({
    super.key,
    required this.flag,
    required this.firstName,
    this.onSee,
  });
  final MissedStreak flag;
  final String firstName;
  final VoidCallback? onSee;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final list = [
      for (final (title, due) in flag.missed)
        due == null ? title : '$title (${parentDate(due)})',
    ].join(', ');
    return Semantics(
      liveRegion: true,
      child: Glass(
        tint: t.danger.bg,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.report_problem_rounded, color: t.danger.fg, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$firstName has not handed in the last '
                    '${flag.count} assignments',
                    style: text.titleMedium?.copyWith(
                      color: t.danger.fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Not handed in: $list. Please check with $firstName and '
                    'make sure the next assignment is handed in on time.',
                    style: text.bodyMedium,
                  ),
                  if (onSee != null) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: t.danger.fg,
                        foregroundColor: t.onTone,
                      ),
                      onPressed: onSee,
                      child: const Text('See assignments'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The child's assistant for a class, with WhatsApp.
class ContactCard extends StatelessWidget {
  const ContactCard({
    super.key,
    required this.contact,
    required this.childName,
    required this.firstName,
  });
  final Contact contact;
  final String childName;
  final String firstName;

  Future<void> _whatsApp(BuildContext context) async {
    final digits = (contact.phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final hello = 'Hello ${contact.name.split(' ').first}, I am $childName\'s '
        'parent (${contact.className}).';
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(hello)}',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('WhatsApp ${contact.phone}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          AvatarInitials(name: contact.name, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MutedText('$firstName\'s assistant'),
                Text(
                  contact.name,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                MutedText('For ${contact.className}'),
              ],
            ),
          ),
          if ((contact.phone ?? '').isNotEmpty)
            IconButton.filled(
              tooltip: 'Message on WhatsApp',
              style: IconButton.styleFrom(
                backgroundColor: t.success.fg,
                foregroundColor: t.onTone,
              ),
              onPressed: () => _whatsApp(context),
              icon: const Icon(Icons.chat_rounded),
            ),
        ],
      ),
    );
  }
}

/// A thumbnail the website serves behind the parent's sign-in.
class PortalThumb extends ConsumerWidget {
  const PortalThumb({
    super.key,
    required this.url,
    required this.width,
    required this.height,
    this.fallback = Icons.play_arrow_rounded,
    this.fit = BoxFit.cover,
  });
  final String? url;
  final double width;
  final double height;
  final IconData fallback;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final u = url;
    final bytes = u == null || u.isEmpty
        ? null
        : ref.watch(parentThumbProvider(u)).valueOrNull;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: height,
        child: bytes != null
            ? Image.memory(bytes, fit: fit, gaplessPlayback: true)
            : ColoredBox(
                color: t.mediaWell,
                child: Icon(fallback, color: Colors.white54),
              ),
      ),
    );
  }
}
