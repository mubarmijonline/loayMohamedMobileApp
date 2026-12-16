import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/components.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/l10n/language.dart';
import 'models.dart';
import 'repository.dart';
import 'samples.dart';
import 'widgets.dart';
import 'work_detail_screen.dart';

int? _avg(Iterable<num> xs) {
  final l = xs.toList();
  if (l.isEmpty) return null;
  return (l.reduce((a, b) => a + b) / l.length).round();
}

int _byDue(WorkRow a, WorkRow b) {
  final x = a.dueAt, y = b.dueAt;
  if (x == null && y == null) return 0;
  if (x == null) return 1;
  if (y == null) return -1;
  return x.compareTo(y);
}

/// Exams, as the website's: average, best, latest and how many are marked;
/// marks over time; a card per marked exam with the start of the teacher's
/// note; then what waits for marks and what is coming.
class ParentExamsScreen extends ConsumerWidget {
  const ParentExamsScreen({super.key, required this.child, this.course});
  final ParentChild child;
  final String? course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = (child.id, course);
    final rows = ref.watch(parentWorkProvider(view));
    return ParentPage(
      onRefresh: () async => ref.invalidate(parentWorkProvider(view)),
      children: [
        BrandHero(
          title: context.tr('Exams', 'الامتحانات'),
          subtitle: child.name,
          portrait: false,
        ),
        AsyncSection<List<WorkRow>>(
          sample: ParentSamples.works,
          value: rows,
          onRetry: () => ref.invalidate(parentWorkProvider(view)),
          builder: (all) => _ExamsBody(child: child, rows: all),
        ),
      ],
    );
  }
}

class _ExamsBody extends StatelessWidget {
  const _ExamsBody({required this.child, required this.rows});
  final ParentChild child;
  final List<WorkRow> rows;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final exams = rows.where((r) => r.isExam).toList();
    final marked = exams.where((r) => r.percent != null).toList()..sort(_byDue);
    final waiting = exams
        .where(
          (r) =>
              r.score == null &&
              (r.states.contains('submitted') || r.states.contains('overdue')),
        )
        .toList();
    final upcoming = exams.where((r) => r.states.contains('pending')).toList()
      ..sort(_byDue);
    final percents = [for (final r in marked) r.percent!];
    final average = _avg(percents);
    final best =
        percents.isEmpty ? null : percents.reduce((a, b) => a > b ? a : b);
    final latest = marked.isEmpty ? null : marked.last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          children: [
            FactTile(
              label: context.tr('Exams average', 'متوسط الامتحانات'),
              value: average == null ? '-' : '$average',
              unit: average == null ? null : '%',
              progress: average,
            ),
            FactTile(
              label: context.tr('Best', 'أعلى درجة'),
              value: best == null ? '-' : fmtNum(best),
              unit: best == null ? null : '%',
            ),
            FactTile(
              label: context.tr('Latest', 'آخر امتحان'),
              value: latest == null ? '-' : fmtNum(latest.percent!),
              unit: latest == null ? null : '%',
              foot: latest == null ? null : MutedText(latest.title),
            ),
            FactTile(
              label: context.tr('Exams marked', 'امتحانات اتصححت'),
              value: '${marked.length}',
              unit: '/${exams.length}',
            ),
          ],
        ),
        if (marked.length > 1) ...[
          const SizedBox(height: 16),
          SectionCard(
            title:
                context.tr('Exam marks over time', 'درجات الامتحانات بالترتيب'),
            child: TrendBars(
              points: [
                for (final r in marked)
                  TrendPoint(id: r.id, title: r.title, percent: r.percent!),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (marked.isEmpty)
          Glass(
            child: EmptyState(
              title: context.tr(
                'No marked exams yet',
                'لسه مفيش امتحانات اتصححت',
              ),
              message: context.tr(
                'Marked exams appear here once they are published.',
                'الامتحانات اللي اتصححت هتظهر هنا أول ما تتنشر.',
              ),
              icon: Icons.fact_check_outlined,
            ),
          )
        else
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            children: [
              for (final r in marked.reversed) _ExamCard(child: child, row: r),
            ],
          ),
        if (waiting.isNotEmpty || upcoming.isNotEmpty) ...[
          const SizedBox(height: 16),
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            children: [
              SectionCard(
                title: context.tr('Waiting for marks', 'لسه ما اتصححش'),
                child: waiting.isEmpty
                    ? MutedText(
                        context.tr(
                          'Nothing due right now.',
                          'مفيش حاجة دلوقتي.',
                        ),
                      )
                    : Column(
                        children: [
                          for (final r in waiting)
                            _PlainRow(
                              child: child,
                              row: r,
                              icon: Icons.hourglass_top_rounded,
                              tone: t.info,
                            ),
                        ],
                      ),
              ),
              SectionCard(
                title: context.tr('Coming exams', 'الامتحانات الجاية'),
                child: upcoming.isEmpty
                    ? MutedText(
                        context.tr(
                          'Nothing due right now.',
                          'مفيش حاجة دلوقتي.',
                        ),
                      )
                    : Column(
                        children: [
                          for (final r in upcoming)
                            _PlainRow(
                              child: child,
                              row: r,
                              icon: Icons.event_outlined,
                              tone: t.info,
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.child, required this.row});
  final ParentChild child;
  final WorkRow row;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Glass(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ParentWorkDetailScreen(child: child, workId: row.id),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (row.score != null) MarkRing(score: row.score!, size: 76),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.title, style: text.titleMedium),
                MutedText(
                  [
                    row.guestOf == null
                        ? row.className
                        : context.tr(
                            'Sat with ${row.guestOf}',
                            'امتحن مع ${row.guestOf}',
                          ),
                    parentDate(row.dueAt),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  maxLines: 2,
                ),
                if (row.states.contains('cheated')) ...[
                  const SizedBox(height: 6),
                  StatePills(row: row),
                ],
                if (row.notePreview.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    row.notePreview,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlainRow extends StatelessWidget {
  const _PlainRow({
    required this.child,
    required this.row,
    required this.icon,
    required this.tone,
  });
  final ParentChild child;
  final WorkRow row;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ParentWorkDetailScreen(child: child, workId: row.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              ToneIcon(icon: icon, tone: tone, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    MutedText(
                      [row.className, parentDate(row.dueAt, withDay: true)]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                    ),
                    const SizedBox(height: 4),
                    StatePills(row: row),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// Assignments, as the website's: the score (marks where marked, else how
/// much was done), how many handed in and marked, and every assignment.
class ParentHomeworkScreen extends ConsumerWidget {
  const ParentHomeworkScreen({super.key, required this.child, this.course});
  final ParentChild child;
  final String? course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = (child.id, course);
    final rows = ref.watch(parentWorkProvider(view));
    final summary = ref.watch(parentSummaryProvider(view)).valueOrNull;
    return ParentPage(
      onRefresh: () async {
        ref
          ..invalidate(parentWorkProvider(view))
          ..invalidate(parentSummaryProvider(view));
      },
      children: [
        BrandHero(
          title: context.tr('Assignments', 'الواجبات'),
          subtitle: child.name,
          portrait: false,
        ),
        if (summary?.missedStreak != null)
          MissedStreakBanner(
            flag: summary!.missedStreak!,
            firstName: child.firstName,
          ),
        AsyncSection<List<WorkRow>>(
          sample: ParentSamples.works,
          value: rows,
          onRetry: () => ref.invalidate(parentWorkProvider(view)),
          builder: (all) => _HomeworkBody(child: child, rows: all),
        ),
      ],
    );
  }
}

class _HomeworkBody extends StatelessWidget {
  const _HomeworkBody({required this.child, required this.rows});
  final ParentChild child;
  final List<WorkRow> rows;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final homework = rows.where((r) => !r.isExam).toList();
    final due = homework
        .where(
          (r) => r.states.contains('submitted') || r.states.contains('overdue'),
        )
        .toList();
    final handed = due.where((r) => r.states.contains('submitted')).length;
    final average = _avg([
      for (final r in due)
        if (r.value != null) r.value!,
    ]);
    final marked = due.where((r) => r.score != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          phone: 2,
          tablet: 3,
          children: [
            FactTile(
              label: context.tr('Assignments', 'الواجبات'),
              value: average == null ? '-' : '$average',
              unit: average == null ? null : '%',
              progress: average,
              foot: MutedText(
                context.tr(
                  'Marks where marked, else how much was done',
                  'الدرجة لو اتصحح، ولو لأ قد إيه اتعمل منه',
                ),
                maxLines: 3,
              ),
            ),
            FactTile(
              label: context.tr('Handed in', 'اتسلم'),
              value: '$handed',
              unit: '/${due.length}',
              progress: due.isEmpty ? 0 : 100 * handed / due.length,
            ),
            FactTile(
              label: context.tr('Marked', 'اتصحح'),
              value: '$marked',
              unit: '/${due.length}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: context.tr('All assignments', 'كل الواجبات'),
          child: homework.isEmpty
              ? MutedText(context.tr('Nothing here yet.', 'لسه مفيش حاجة هنا.'))
              : Column(
                  children: [
                    for (final (i, r) in homework.indexed) ...[
                      if (i > 0) Divider(color: t.border),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ParentWorkDetailScreen(
                              child: child,
                              workId: r.id,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    MutedText(
                                      [
                                        r.className,
                                        if (r.dueAt != null)
                                          context.tr(
                                            'Due ${parentDate(r.dueAt, withDay: true)}',
                                            'آخر ميعاد يوم ${parentDate(r.dueAt, withDay: true)}',
                                          ),
                                      ].where((s) => s.isNotEmpty).join(' · '),
                                      maxLines: 2,
                                    ),
                                    const SizedBox(height: 6),
                                    StatePills(row: r),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              _Measure(row: r),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// The mark if one was published, else how much of it was done.
class _Measure extends StatelessWidget {
  const _Measure({required this.row});
  final WorkRow row;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final score = row.score;
    if (score?.percent != null) {
      final tone = percentTone(context, score!.percent);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${fmtNum(score.percent!)}%',
            style: text.titleLarge?.copyWith(
              color: tone.fg,
              fontWeight: FontWeight.w700,
            ),
          ),
          MutedText(markText(score.grade, score.max)),
        ],
      );
    }
    final c = row.completion;
    if (c != null) {
      final tone = percentTone(context, c.percent);
      return SizedBox(
        width: 112,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              c.percent > 0
                  ? context.tr(
                      '${fmtNum(c.percent)}% done',
                      'اتعمل ${fmtNum(c.percent)}%',
                    )
                  : context.tr('Not handed in', 'ما اتسلمش'),
              style: text.labelLarge?.copyWith(color: tone.fg),
            ),
            const SizedBox(height: 4),
            ProgressBar(value: (c.percent / 100).toDouble(), color: tone.fg),
            if (c.pagesTotal != null && c.pagesDone != null)
              MutedText(
                context.tr(
                  '${c.pagesDone} of ${c.pagesTotal} pages',
                  '${c.pagesDone} من ${arPages(c.pagesTotal!)}',
                ),
              ),
          ],
        ),
      );
    }
    return Icon(Icons.chevron_right_rounded, color: t.textDisabled);
  }
}
