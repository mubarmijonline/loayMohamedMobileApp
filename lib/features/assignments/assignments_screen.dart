import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import '../_shared/samples.dart';
import '../_shared/status.dart';
import '../providers.dart';

/// Tasks, as the website's Assignments and Exams pages in one tab: work
/// grouped by where it stands, a calendar tile coloured to match, and for
/// exams a strip of results.
class AssignmentsScreen extends ConsumerStatefulWidget {
  const AssignmentsScreen({super.key, this.type});

  /// 'homework' or 'quiz' to open on; homework by default.
  final String? type;

  @override
  ConsumerState<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends ConsumerState<AssignmentsScreen> {
  late bool _exams = widget.type == 'quiz';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(assignmentsProvider(null));
    final loading = all.isLoading && !all.hasValue;
    final items = loading
        ? Samples.tasks(exams: _exams)
        : (all.valueOrNull ?? const <Assignment>[])
            .where((a) => isExam(a) == _exams)
            .toList();
    final open = items.where((a) => !a.isSubmitted).toList();
    final overdue = open.where((a) => a.isOverdue).length;
    final done = items.length - open.length;
    final stat = open.isEmpty
        ? 'All caught up · $done done'
        : '${open.length} to do${overdue > 0 ? ' · $overdue overdue' : ''}';

    final body = PageScroll(
      onRefresh: () async {
        ref.invalidate(assignmentsProvider(null));
        await ref
            .read(assignmentsProvider(null).future)
            .catchError((_) => <Assignment>[]);
      },
      children: [
        BrandHero(
          title: _exams ? 'Exams' : 'Homework',
          subtitle: _exams
              ? 'Exams and assessments from your courses.'
              : 'Homework from your courses.',
          stat: all.hasValue ? stat : (loading ? kStatPending : null),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Homework')),
            ButtonSegment(value: true, label: Text('Exams')),
          ],
          selected: {_exams},
          onSelectionChanged: (s) => setState(() => _exams = s.first),
        ),
        if (all.hasError && !all.hasValue)
          Glass(
            child: ErrorStateView(
              message: all.error is AppFailure
                  ? (all.error! as AppFailure).message
                  : 'Your work could not be loaded.',
              onRetry: () => ref.invalidate(assignmentsProvider(null)),
            ),
          )
        else if (items.isEmpty)
          Glass(
            child: EmptyState(
              title: _exams ? 'No exams yet' : 'No homework yet',
              message: 'New work from your teacher will show here.',
              icon: _exams ? Icons.fact_check_outlined : Icons.task_alt_rounded,
            ),
          )
        else ...[
          if (_exams) Bones(loading: loading, child: _Results(items: items)),
          for (final g in _groups(items))
            Bones(loading: loading, child: _GroupCard(group: g)),
        ],
      ],
    );

    // Opened on its own (the /assignments and /quizzes routes), not as a tab.
    final standalone = ModalRoute.of(context)?.canPop ?? false;
    if (!standalone) return body;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(_exams ? 'Exams' : 'Homework')),
      body: body,
    );
  }
}

class _Group {
  _Group(this.title, this.items);
  final String title;
  final List<Assignment> items;
}

/// Overdue, This week, Later, No due date; then done work by month, newest
/// first, as the website groups it.
List<_Group> _groups(List<Assignment> items, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final weekEnd = today.add(const Duration(days: 7));
  final overdue = <Assignment>[];
  final week = <Assignment>[];
  final later = <Assignment>[];
  final undated = <Assignment>[];
  final doneByMonth = <DateTime, List<Assignment>>{};
  for (final a in items) {
    final due = a.dueAt?.toLocal();
    if (a.isSubmitted) {
      final at = a.submission?.submittedAt?.toLocal() ?? due ?? today;
      doneByMonth.putIfAbsent(DateTime(at.year, at.month), () => []).add(a);
    } else if (due == null) {
      undated.add(a);
    } else if (a.isOverdue) {
      overdue.add(a);
    } else if (due.isBefore(weekEnd)) {
      week.add(a);
    } else {
      later.add(a);
    }
  }
  int byDue(Assignment a, Assignment b) =>
      (a.dueAt ?? today).compareTo(b.dueAt ?? today);
  return [
    if (overdue.isNotEmpty) _Group('Overdue', overdue..sort(byDue)),
    if (week.isNotEmpty) _Group('This week', week..sort(byDue)),
    if (later.isNotEmpty) _Group('Later', later..sort(byDue)),
    if (undated.isNotEmpty) _Group('No due date', undated),
    for (final m in doneByMonth.keys.toList()..sort((a, b) => b.compareTo(a)))
      _Group(
        'Done · ${DateFormat('MMMM y').format(m)}',
        newestFirst(doneByMonth[m]!),
      ),
  ];
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});
  final _Group group;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: group.title,
      trailing: ToneChip(
        label: '${group.items.length}',
        tone: context.tokens.neutral,
        outlined: false,
      ),
      child: Column(
        children: [
          for (final (i, a) in group.items.indexed) ...[
            if (i > 0) Divider(color: context.tokens.border),
            _TaskRow(item: a),
          ],
        ],
      ),
    );
  }
}

/// A piece of work with a calendar tile coloured by where it stands, and a
/// score ring once it is marked.
class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.item});
  final Assignment item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final status = WorkStatus.of(context, item);
    final pct = percentOf(item);
    final due = item.dueAt?.toLocal();
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).pushNamed('/assignments/${item.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _CalendarTile(date: due, tone: status.tone),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (item.guestOf != null)
                    MutedText('Sat with ${item.guestOf!.className}')
                  else if ((item.subjectName ?? '').isNotEmpty)
                    MutedText(item.subjectName!),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ToneChip(label: status.label, tone: status.tone),
                      if (item.gradeLetter != null)
                        ToneChip(
                          label: 'Grade ${item.gradeLetter}',
                          tone: t.success,
                          outlined: false,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (pct != null) ...[
              const SizedBox(width: 10),
              ScoreRing(percent: pct, size: 50, stroke: 4, color: t.success.fg),
            ],
          ],
        ),
      ),
    );
  }
}

class _CalendarTile extends StatelessWidget {
  const _CalendarTile({required this.date, required this.tone});
  final DateTime? date;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final d = date;
    return Container(
      width: 52,
      height: 56,
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.line),
      ),
      child: d == null
          ? Icon(Icons.event_busy_outlined, color: tone.fg)
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat('MMM').format(d).toUpperCase(),
                  style: text.labelSmall?.copyWith(
                    color: tone.fg,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  '${d.day}',
                  style: text.titleLarge?.copyWith(
                    color: tone.fg,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Latest (with its change), average and best, and a bar per marked exam,
/// oldest to newest.
class _Results extends StatelessWidget {
  const _Results({required this.items});
  final List<Assignment> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final marked = newestFirst(items.where((a) => percentOf(a) != null))
        .reversed
        .take(8)
        .toList();
    if (marked.isEmpty) return const SizedBox.shrink();
    final pcts = [for (final a in marked) percentOf(a)!];
    final latest = pcts.last;
    final latestGrade = marked.last.gradeLetter;
    final change =
        pcts.length > 1 ? (latest - pcts[pcts.length - 2]).round() : 0;
    final avg = pcts.reduce((a, b) => a + b) / pcts.length;
    final best = pcts.reduce((a, b) => a > b ? a : b);

    // The change sits under its number, and a number shrinks rather than
    // spill: side by side, "66% ▼28" ran into the Grade column on a phone.
    Widget fact(String label, String value, [Widget? extra]) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MutedText(label),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (extra != null) extra,
            ],
          ),
        );

    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              fact(
                'Latest',
                '${latest.round()}%',
                change == 0
                    ? null
                    : Text(
                        '${change > 0 ? '▲' : '▼'} ${change.abs()} on last',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium?.copyWith(
                          color: change > 0 ? t.success.fg : t.danger.fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              if (latestGrade != null) fact('Grade', latestGrade),
              fact('Average', '${avg.round()}%'),
              fact('Best', '${best.round()}%'),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 96,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, p) in pcts.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 56),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${p.round()}',
                            style: text.labelSmall
                                ?.copyWith(color: t.textSecondary),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 70 * (p / 100).clamp(0.06, 1),
                            decoration: BoxDecoration(
                              color: isBones(context)
                                  ? t.surface2
                                  : i == pcts.length - 1
                                      ? t.success.fg
                                      : t.success.fg.withValues(alpha: 0.55),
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
          ),
          const SizedBox(height: 8),
          MutedText(
            'Your last ${pcts.length} marked '
            '${pcts.length == 1 ? 'exam' : 'exams'}, oldest to newest',
          ),
        ],
      ),
    );
  }
}
