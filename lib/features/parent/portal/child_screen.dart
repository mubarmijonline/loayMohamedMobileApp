import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/bones.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/l10n/language.dart';
import '../../notifications/notice_banner.dart';
import 'attendance_screen.dart';
import 'learning_screen.dart';
import 'models.dart';
import 'repository.dart';
import 'samples.dart';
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
      tooltip: context.tr('Notifications', 'الإشعارات'),
      icon: const Icon(Icons.notifications_none_rounded),
      onPressed: () => showParentNotices(context, _child),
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandHero(
              title: _child.name,
              // Its room is kept until it is known.
              subtitle: courseLine.isEmpty ? ' ' : courseLine,
            ),
            if (widget.home) const NoticeBanner(parent: true),
          ],
        ),
        if (several)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (id, label) in [
                (null, context.tr('All courses', 'كل الكورسات')),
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
              (
                context.tr('Exams', 'الامتحانات'),
                Icons.fact_check_outlined,
                0,
              ),
              (
                context.tr('Assignments', 'الواجبات'),
                Icons.assignment_outlined,
                1,
              ),
              (
                context.tr('Learning', 'المحتوى'),
                Icons.play_circle_outline_rounded,
                2,
              ),
              (
                context.tr('Attendance', 'الحضور'),
                Icons.event_available_outlined,
                3,
              ),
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
          sample: ParentSamples.summary,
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
}

/// What the school has told the parent about [child], newest first. One about
/// a piece of work opens it.
void showParentNotices(BuildContext context, ParentChild child) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (context, scroll) => Consumer(
        builder: (context, ref, _) {
          final notices = ref.watch(parentNoticesProvider(child.id));
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text(
                context.tr('Notifications', 'الإشعارات'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...notices.when(
                loading: () => [
                  Bones(
                    child: Column(
                      children: [
                        for (var i = 0; i < 4; i++)
                          const ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('New homework is set'),
                            subtitle: Text(
                              'Homework on algebra is due on Saturday.\n'
                              'Saturday 12 October',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                error: (_, __) => [
                  MutedText(
                    context.tr(
                      'These could not be loaded.',
                      'حصلت مشكلة وما قدرناش نحمّل الإشعارات.',
                    ),
                  ),
                ],
                data: (list) => list.isEmpty
                    ? [
                        MutedText(
                          context.tr(
                            'Nothing new from the school yet.',
                            'لسه مفيش جديد من فريق مستر لؤي.',
                          ),
                        ),
                      ]
                    : [
                        for (final n in list)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              context.tr(
                                n.title,
                                n.titleAr.isEmpty ? n.title : n.titleAr,
                              ),
                            ),
                            trailing: n.workId.isEmpty
                                ? null
                                : const Icon(Icons.chevron_right_rounded),
                            onTap: n.workId.isEmpty
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ParentWorkDetailScreen(
                                          child: child,
                                          workId: n.workId,
                                        ),
                                      ),
                                    ),
                            subtitle: Text(
                              [
                                context.tr(
                                  n.message,
                                  n.messageAr.isEmpty ? n.message : n.messageAr,
                                ),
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
              label: context.tr('Exams average', 'متوسط الامتحانات'),
              value: s.examsAverage == null ? '-' : fmtNum(s.examsAverage!),
              unit: s.examsAverage == null ? null : '%',
              progress: s.examsAverage,
              foot: s.examsAverage == null
                  ? MutedText(
                      context.tr(
                        'No published marks yet',
                        'لسه مفيش درجات متعلنة',
                      ),
                      maxLines: 2,
                    )
                  : ToneChip(
                      label: s.examsAverage! >= 50
                          ? context.tr('On track', 'ماشي كويس')
                          : context.tr('Needs attention', 'محتاج متابعة'),
                      tone: percentTone(context, s.examsAverage),
                      outlined: false,
                    ),
            ),
            FactTile(
              label: context.tr('Assignments', 'الواجبات'),
              value:
                  s.homeworkAverage == null ? '-' : fmtNum(s.homeworkAverage!),
              unit: s.homeworkAverage == null ? null : '%',
              progress: s.homeworkAverage,
              foot: MutedText(
                context.tr(
                  '${s.homeworkHandedIn} of ${s.homeworkDue} handed in',
                  'اتسلم ${s.homeworkHandedIn} من ${s.homeworkDue}',
                ),
              ),
            ),
            FactTile(
              label: context.tr('Attendance', 'الحضور'),
              value: s.attendanceRate == null ? '-' : fmtNum(s.attendanceRate!),
              unit: s.attendanceRate == null ? null : '%',
              foot: absent > 0
                  ? ToneChip(
                      label: context.tr(
                        '$absent absent',
                        'غايب ${_arTimes(absent)}',
                      ),
                      tone: t.danger,
                    )
                  : excused > 0
                      ? ToneChip(
                          label: context.tr(
                            '$excused excused',
                            'غايب بعذر ${_arTimes(excused)}',
                          ),
                          tone: t.warning,
                        )
                      : s.onlineThisWeek == null
                          ? null
                          : MutedText(
                              context.tr(
                                'Extra online this week: '
                                    '${s.onlineThisWeek!.attended} of '
                                    '${s.onlineThisWeek!.perWeek}',
                                'أونلاين إضافي الأسبوع ده: '
                                    '${s.onlineThisWeek!.attended} من '
                                    '${s.onlineThisWeek!.perWeek}',
                              ),
                              maxLines: 2,
                            ),
            ),
            FactTile(
              label: context.tr('Lessons watched', 'الدروس اللي اتشافت'),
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
          title: context.tr('Exams so far', 'الامتحانات لحد دلوقتي'),
          trailing: latest == null
              ? null
              : TextButton(
                  onPressed: () => onOpen(
                    ParentWorkDetailScreen(child: child, workId: latest.id),
                  ),
                  child: Text(context.tr('View paper', 'شوف الورقة')),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (s.examTrend.isEmpty)
                MutedText(
                  context.tr(
                    'Marked exams appear here once they are published.',
                    'الامتحانات اللي اتصححت هتظهر هنا أول ما تتعلن.',
                  ),
                  maxLines: 2,
                )
              else
                TrendBars(points: s.examTrend),
              if (latest != null && latest.parentNote.isNotEmpty) ...[
                Divider(height: 28, color: t.border),
                MutedText(
                  context.tr(
                    'A note for you · ${latest.title}',
                    'ملاحظة لحضرتك · ${latest.title}',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 4),
                Text(
                  latest.parentNote,
                  textDirection: proseDirection(latest.parentNote),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: context.tr('Coming up', 'المواعيد الجاية'),
          child: s.comingUp.isEmpty
              ? MutedText(
                  context.tr(
                    'Nothing due right now.',
                    'مفيش حاجة مطلوبة دلوقتي.',
                  ),
                )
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
                              context.tr(
                                'Due ${parentDate(a.dueAt, withDay: true)}',
                                'آخر ميعاد ${parentDate(a.dueAt, withDay: true)}',
                              ),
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
          title: context.tr('Latest material', 'أحدث المحتوى'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: MutedText(
                      context.tr('New videos', 'فيديوهات جديدة'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onOpen(
                      ParentLearningScreen(child: child, course: course),
                    ),
                    child: Text(context.tr('See all', 'عرض الكل')),
                  ),
                ],
              ),
              if (s.latestVideos.isEmpty)
                MutedText(context.tr('No lessons yet.', 'لسه مفيش دروس.'))
              else
                for (final v in s.latestVideos) LessonRow(lesson: v),
              Divider(height: 28, color: t.border),
              Row(
                children: [
                  Expanded(
                    child: MutedText(
                      context.tr('New session PDFs', 'ملفات الحصص الجديدة'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onOpen(
                      ParentLearningScreen(
                        child: child,
                        course: course,
                        tab: LearningTab.pdfs,
                      ),
                    ),
                    child: Text(context.tr('See all', 'عرض الكل')),
                  ),
                ],
              ),
              if (s.latestPdfs.isEmpty)
                MutedText(
                  context.tr(
                    'No session PDFs yet.',
                    'لسه مفيش ملفات للحصص.',
                  ),
                )
              else
                for (final p in s.latestPdfs) FileRow(file: p),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ToneChip(
                  label: context.tr(
                    '${child.firstName} can read these',
                    'متاحة لـ${child.firstName} كمان',
                  ),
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
            title: context.tr('Questions?', 'عند حضرتك سؤال؟'),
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

/// "3 times" in Arabic: مرة، مرتين، 3 مرات، 11 مرة.
String _arTimes(int n) => switch (n) {
      1 => 'مرة',
      2 => 'مرتين',
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n مرات',
      _ => '$n مرة',
    };
