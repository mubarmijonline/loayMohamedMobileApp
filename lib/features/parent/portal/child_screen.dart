import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import 'attendance_screen.dart';
import 'learning_screen.dart';
import 'models.dart';
import 'repository.dart';
import 'widgets.dart';
import 'work_detail_screen.dart';
import 'work_screens.dart';
import '../parent_home_screen.dart';

/// One child, as the website's parent Home: the facts, exams so far with
/// the teacher's note, what is coming up, reports, the latest material and
/// the child's assistant. A child in several courses can look at one.
class ParentChildScreen extends ConsumerStatefulWidget {
  const ParentChildScreen({super.key, required this.child, this.home = false});
  final ParentChild child;

  /// The parent's home (one child linked): the home bar (profile, sign out)
  /// in place of Back.
  final bool home;

  @override
  ConsumerState<ParentChildScreen> createState() => _ParentChildScreenState();
}

class _ParentChildScreenState extends ConsumerState<ParentChildScreen> {
  /// The course being looked at; null is all of them.
  String? _course;

  ParentChild get _child => widget.child;

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final view = (_child.id, _course);
    final summary = ref.watch(parentSummaryProvider(view));
    final several = _child.classes.length > 1;
    final courseLine = _course == null
        ? _child.courseLine
        : _child.classes
            .firstWhere(
              (c) => c.id == _course,
              orElse: () => const ChildClass(id: '', name: ''),
            )
            .courseLine;

    final notices = IconButton(
      tooltip: 'Notifications',
      icon: const Icon(Icons.notifications_none_rounded),
      onPressed: () => _showNotices(context),
    );
    return ParentPage(
      appBar: widget.home ? ParentHomeBar(extra: [notices]) : null,
      actions: [notices, const SizedBox(width: 4)],
      onRefresh: () async {
        ref.invalidate(parentSummaryProvider(view));
        await ref
            .read(parentSummaryProvider(view).future)
            .catchError((_) => const Summary());
      },
      children: [
        BrandHero(
          title: _child.name,
          subtitle: courseLine.isEmpty ? null : courseLine,
        ),
        if (several)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (id, label) in [
                (null, 'All courses'),
                for (final c in _child.classes) (c.id, c.name),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _course == id,
                  onSelected: (_) => setState(() => _course = id),
                ),
            ],
          ),
        ResponsiveGrid(
          phone: 2,
          tablet: 4,
          children: [
            for (final (label, icon, page) in [
              ('Exams', Icons.fact_check_outlined, 0),
              ('Assignments', Icons.assignment_outlined, 1),
              ('Learning', Icons.play_circle_outline_rounded, 2),
              ('Attendance', Icons.event_available_outlined, 3),
            ])
              Glass(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                onTap: () => _open(
                  switch (page) {
                    0 => ParentExamsScreen(child: _child, course: _course),
                    1 => ParentHomeworkScreen(child: _child, course: _course),
                    2 => ParentLearningScreen(child: _child, course: _course),
                    _ => ParentAttendanceScreen(child: _child, course: _course),
                  },
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ToneIcon(icon: icon, tone: t.info, size: 38),
                    const SizedBox(height: 10),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
        AsyncSection<Summary>(
          value: summary,
          onRetry: () => ref.invalidate(parentSummaryProvider(view)),
          builder: (s) => _SummaryBody(
            child: _child,
            course: _course,
            summary: s,
            onOpen: _open,
          ),
        ),
      ],
    );
  }

  void _showNotices(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, scroll) => Consumer(
          builder: (context, ref, _) {
            final notices = ref.watch(parentNoticesProvider(_child.id));
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Text(
                  'Notifications',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                ...notices.when(
                  loading: () => const [LinearProgressIndicator()],
                  error: (_, __) =>
                      const [MutedText('These could not be loaded.')],
                  data: (list) => list.isEmpty
                      ? const [MutedText('Nothing new from the school yet.')]
                      : [
                          for (final n in list)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(n.title),
                              subtitle: Text(
                                [
                                  n.message,
                                  parentDate(n.createdAt, withDay: true),
                                ].where((s) => s.isNotEmpty).join('\n'),
                              ),
                            ),
                        ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryBody extends ConsumerWidget {
  const _SummaryBody({
    required this.child,
    required this.course,
    required this.summary,
    required this.onOpen,
  });

  final ParentChild child;
  final String? course;
  final Summary summary;
  final void Function(Widget page) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = summary;
    final latest = s.latestExam;
    final absent = s.attendanceCounts['absent'] ?? 0;
    final excused = s.attendanceCounts['excused'] ?? 0;
    final contacts = [
      for (final c in s.contacts.isEmpty ? child.contacts : s.contacts)
        if (!c.shared && (course == null || c.classId == course)) c,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.missedStreak != null) ...[
          MissedStreakBanner(
            flag: s.missedStreak!,
            firstName: child.firstName,
            onSee: () =>
                onOpen(ParentHomeworkScreen(child: child, course: course)),
          ),
          const SizedBox(height: 16),
        ],
        ResponsiveGrid(
          children: [
            FactTile(
              label: 'Exams average',
              value: s.examsAverage == null ? '-' : fmtNum(s.examsAverage!),
              unit: s.examsAverage == null ? null : '%',
              progress: s.examsAverage,
              foot: s.examsAverage == null
                  ? const MutedText('No published marks yet', maxLines: 2)
                  : ToneChip(
                      label: s.examsAverage! >= 50
                          ? 'On track'
                          : 'Needs attention',
                      tone: percentTone(context, s.examsAverage),
                      outlined: false,
                    ),
            ),
            FactTile(
              label: 'Assignments',
              value:
                  s.homeworkAverage == null ? '-' : fmtNum(s.homeworkAverage!),
              unit: s.homeworkAverage == null ? null : '%',
              progress: s.homeworkAverage,
              foot: MutedText(
                '${s.homeworkHandedIn} of ${s.homeworkDue} handed in',
              ),
            ),
            FactTile(
              label: 'Attendance',
              value: s.attendanceRate == null ? '-' : fmtNum(s.attendanceRate!),
              unit: s.attendanceRate == null ? null : '%',
              foot: absent > 0
                  ? ToneChip(label: '$absent absent', tone: t.danger)
                  : excused > 0
                      ? ToneChip(label: '$excused excused', tone: t.warning)
                      : s.onlineThisWeek == null
                          ? null
                          : MutedText(
                              'Extra online this week: '
                              '${s.onlineThisWeek!.attended} of '
                              '${s.onlineThisWeek!.perWeek}',
                              maxLines: 2,
                            ),
            ),
            FactTile(
              label: 'Lessons watched',
              value: '${s.lessonsWatched}',
              unit: '/${s.lessonsTotal}',
              progress: s.lessonsTotal == 0
                  ? 0
                  : 100 * s.lessonsWatched / s.lessonsTotal,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Exams so far',
          trailing: latest == null
              ? null
              : TextButton(
                  onPressed: () => onOpen(
                    ParentWorkDetailScreen(child: child, workId: latest.id),
                  ),
                  child: const Text('View paper'),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (s.examTrend.isEmpty)
                const MutedText(
                  'Marked exams appear here once they are published.',
                  maxLines: 2,
                )
              else
                TrendBars(points: s.examTrend),
              if (latest != null && latest.parentNote.isNotEmpty) ...[
                Divider(height: 28, color: t.border),
                MutedText('A note for you · ${latest.title}', maxLines: 2),
                const SizedBox(height: 4),
                Text(
                  latest.parentNote,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Coming up',
          child: s.comingUp.isEmpty
              ? const MutedText('Nothing due right now.')
              : Column(
                  children: [
                    for (final a in s.comingUp)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ToneIcon(
                          icon: Icons.event_note_outlined,
                          tone: t.info,
                          size: 38,
                        ),
                        title: Text(a.title),
                        subtitle: Text(
                          [
                            if (child.classes.length > 1 && course == null)
                              a.className,
                            if (a.dueAt != null)
                              'Due ${parentDate(a.dueAt, withDay: true)}',
                          ].join(' · '),
                        ),
                        onTap: () => onOpen(
                          ParentWorkDetailScreen(child: child, workId: a.id),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        ReportsCard(childId: child.id, classId: course),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Latest material',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: MutedText('New videos')),
                  TextButton(
                    onPressed: () => onOpen(
                      ParentLearningScreen(child: child, course: course),
                    ),
                    child: const Text('See all'),
                  ),
                ],
              ),
              if (s.latestVideos.isEmpty)
                const MutedText('No lessons yet.')
              else
                for (final v in s.latestVideos) LessonRow(lesson: v),
              Divider(height: 28, color: t.border),
              Row(
                children: [
                  const Expanded(child: MutedText('New session PDFs')),
                  TextButton(
                    onPressed: () => onOpen(
                      ParentLearningScreen(
                        child: child,
                        course: course,
                        tab: LearningTab.pdfs,
                      ),
                    ),
                    child: const Text('See all'),
                  ),
                ],
              ),
              if (s.latestPdfs.isEmpty)
                const MutedText('No session PDFs yet.')
              else
                for (final p in s.latestPdfs) FileRow(file: p),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ToneChip(
                  label: '${child.firstName} can read these',
                  tone: t.info,
                  outlined: false,
                ),
              ),
            ],
          ),
        ),
        if (contacts.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Questions?',
            child: Column(
              children: [
                for (final c in contacts) ...[
                  ContactCard(
                    contact: c,
                    childName: child.name,
                    firstName: child.firstName,
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
