import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/bones.dart';
import '../../../core/design/components.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/error/failures.dart';
import '../../../core/l10n/language.dart';
import 'models.dart';
import 'repository.dart';

/// Pieces the parent pages share, worded as the website's parent portal.

String fmtNum(num n) =>
    n == n.roundToDouble() ? n.round().toString() : n.toStringAsFixed(1);

/// A count in Egyptian Arabic: 1 واجب, 2 واجبين, 3 واجبات, 11 واجب.
String arCount(int n, String one, String two, String few) => switch (n) {
      1 => one,
      2 => two,
      >= 3 && <= 10 => '$n $few',
      _ => '$n $one',
    };

String arPages(int n) => arCount(n, 'صفحة', 'صفحتين', 'صفحات');

/// "17 / 20" kept in that order when the page reads right to left.
String markText(num grade, num? max) =>
    '\u2066${fmtNum(grade)} / ${max == null ? '-' : fmtNum(max)}\u2069';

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
    required this.sample,
  });

  /// What to draw as loading shapes (`samples.dart`).
  final T sample;
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Bones(
        loading: value.isLoading && !value.hasValue,
        child: value.when(
          data: builder,
          loading: () => builder(sample),
          error: (e, _) => Glass(
            child: ErrorStateView(
              message: e is AppFailure
                  ? e.message
                  : context.tr(
                      'This could not be loaded.',
                      'حصلت مشكلة في التحميل.',
                    ),
              onRetry: onRetry,
            ),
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
      if (s.contains('overdue'))
        (context.tr('Not handed in', 'ما اتسلمش'), t.danger),
      if (s.contains('pending'))
        (context.tr('Not due yet', 'لسه ما جاش ميعاده'), t.neutral),
      if (s.contains('submitted') && !s.contains('graded'))
        (
          row.beingMarked
              ? context.tr('Being marked', 'بيتصحح')
              : context.tr('Handed in', 'اتسلم'),
          t.info,
        ),
      if (s.contains('late')) (context.tr('Late', 'متأخر'), t.warning),
      if (s.contains('graded')) (context.tr('Marked', 'اتصحح'), t.success),
      if (s.contains('cheated'))
        (
          row.cheatRole == 'copied'
              ? context.tr(
                  'Cheated: copied from a classmate',
                  'غش: نقل من زميله',
                )
              : row.cheatRole == 'gave answers'
                  ? context.tr(
                      'Cheated: gave answers to a classmate',
                      'غش: إدى الإجابات لزميله',
                    )
                  : context.tr('Cheated', 'غش'),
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
            markText(score.grade, score.max),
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
      if (c.average != null)
        (
          context.tr('Class average', 'متوسط الفصل'),
          '${fmtNum(c.average!)}%',
        ),
      if (c.rankPosition != null && c.rankOf != null)
        (
          context.tr('Rank', 'الترتيب'),
          context.tr(
            '${c.rankPosition} of ${c.rankOf}',
            '${c.rankPosition} من ${c.rankOf}',
          ),
        ),
      if (c.highest != null)
        (
          context.tr('Highest mark', 'أعلى درجة'),
          '${fmtNum(c.highest!)}%',
        ),
    ];
    final top = c.bands.isEmpty
        ? 1
        : c.bands.reduce((a, b) => a > b ? a : b).clamp(1, 1 << 30);
    return SectionCard(
      title: context.tr('Compared with the class', 'مقارنة بالفصل'),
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
            MutedText(context.tr('How the class did', 'درجات الفصل كله')),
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
                        color: isBones(context)
                            ? t.surface2
                            : percentTone(context, p.percent).fg.withValues(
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
  final opening = context.tr('Opening $title…', 'جاري فتح $title…');
  final noApp = context.tr(
    'No app on this phone can open a PDF.',
    'مفيش برنامج على الموبايل ده يفتح ملفات PDF.',
  );
  final failed = context.tr(
    'This file could not be opened.',
    'ما قدرناش نفتح الملف ده.',
  );
  final arabic = context.isAr;
  messenger.showSnackBar(SnackBar(content: Text(opening)));
  try {
    final bytes =
        await ref.read(parentPortalProvider).file(url, classId: classId);
    final dir = await getTemporaryDirectory();
    final safe =
        title.replaceAll(RegExp(r'[^A-Za-z0-9\u0600-\u06FF _-]'), '').trim();
    final file = File(
      '${dir.path}/${safe.isEmpty ? 'document' : safe}.pdf',
    );
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(file.path);
    messenger.hideCurrentSnackBar();
    if (result.type != ResultType.done) {
      messenger.showSnackBar(
        SnackBar(content: Text(noApp)),
      );
    }
  } on Object catch (e) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          e is AppFailure ? failureText(e.message, arabic: arabic) : failed,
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

  static List<(String, String, String, IconData)> _reports(
    BuildContext context,
  ) =>
      [
        (
          'full',
          context.tr('Full report', 'التقرير الكامل'),
          context.tr(
            'Assignments, exams, attendance and videos on one PDF',
            'الواجبات والامتحانات والحضور والفيديوهات في ملف PDF واحد',
          ),
          Icons.summarize_outlined,
        ),
        (
          'assignments',
          context.tr('Assignments report', 'تقرير الواجبات'),
          context.tr(
            'Every one so far, with marks and dates',
            'كل الواجبات لحد دلوقتي، بالدرجات والمواعيد',
          ),
          Icons.assessment_outlined,
        ),
        (
          'exams',
          context.tr('Exams report', 'تقرير الامتحانات'),
          context.tr(
            'Every one so far, with marks and dates',
            'كل الامتحانات لحد دلوقتي، بالدرجات والمواعيد',
          ),
          Icons.assessment_outlined,
        ),
        (
          'attendance',
          context.tr('Attendance report', 'تقرير الحضور'),
          context.tr(
            'Every session, with dates and absences',
            'كل الحصص، بالمواعيد والغياب',
          ),
          Icons.event_available_outlined,
        ),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final repo = ref.read(parentPortalProvider);
    return SectionCard(
      title: context.tr('Reports', 'التقارير'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MutedText(
            context.tr(
              'Made the moment you open them, from the published marks.',
              'بتتعمل أول ما حضرتك تفتحها، من الدرجات اللي اتنشرت.',
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            gap: 10,
            children: [
              for (final (kind, title, hint, icon) in _reports(context))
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
    ].join(context.tr(', ', '، '));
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
                    context.tr(
                      '$firstName has not handed in the last '
                          '${flag.count} assignments',
                      '$firstName ما سلّمش آخر '
                          '${arCount(flag.count, 'واجب', 'واجبين', 'واجبات')}',
                    ),
                    style: text.titleMedium?.copyWith(
                      color: t.danger.fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(
                      'Not handed in: $list. Please check with $firstName and '
                          'make sure the next assignment is handed in on time.',
                      'ما اتسلمش: $list. ياريت حضرتك تتابع مع $firstName '
                          'وتتأكد إن الواجب الجاي يتسلم في ميعاده.',
                    ),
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
                      child:
                          Text(context.tr('See assignments', 'شوف الواجبات')),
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
    final first = contact.name.split(' ').first;
    final hello = context.tr(
      'Hello $first, I am $childName\'s parent (${contact.className}).',
      'أهلاً $first، أنا ولي أمر $childName (${contact.className}).',
    );
    final notOpened = context.tr(
      'WhatsApp ${contact.phone}',
      'واتساب ${contact.phone}',
    );
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(hello)}',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(notOpened)),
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
                MutedText(
                  context.tr('$firstName\'s assistant', 'مساعد $firstName'),
                ),
                Text(
                  contact.name,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                MutedText(
                  context.tr(
                    'For ${contact.className}',
                    'فصل ${contact.className}',
                  ),
                ),
              ],
            ),
          ),
          if ((contact.phone ?? '').isNotEmpty)
            IconButton.filled(
              tooltip: context.tr(
                'Message on WhatsApp',
                'ابعت رسالة على واتساب',
              ),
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
