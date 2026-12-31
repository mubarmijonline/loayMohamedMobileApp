import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_shell.dart';
import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/providers.dart';
import '../_shared/models.dart';
import '../_shared/samples.dart';
import '../_shared/status.dart';
import '../auth/presentation/auth_controller.dart';
import '../notifications/notice_banner.dart';
import '../notifications/notifications_controller.dart';
import '../providers.dart';
import '../subjects/web_courses.dart';
import '../attendance/checkin_banner.dart';
import '../library/find_question.dart';
import '../library/library_links.dart';
import '../library/library_repository.dart';

/// What was on Home last time, as counts only, so the loading shapes are this
/// student's page and not a typical one.
class HomeShape {
  const HomeShape({
    this.courses = 1,
    this.exam = 2,
    this.work = 3,
    this.library = 2,
    this.notifications = 3,
  });

  final int courses;

  /// The exam tile: 0 none marked, 1 a mark, 2 a mark and a grade.
  final int exam;
  final int work;
  final int library;
  final int notifications;

  static HomeShape parse(String? raw) {
    final n = [
      for (final p in (raw ?? '').split(','))
        if (int.tryParse(p) case final v?) v.clamp(0, 10),
    ];
    if (n.length != 5) return const HomeShape();
    return HomeShape(
      courses: n[0],
      exam: n[1],
      work: n[2],
      library: n[3],
      notifications: n[4],
    );
  }

  @override
  String toString() => '$courses,$exam,$work,$library,$notifications';
}

/// Home, as the website's dashboard: a welcome, the course, four facts that
/// each open their page, the courses, upcoming work and recent notifications.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final classes = ref.watch(studentClassesProvider);
    final work = ref.watch(assignmentsProvider(null));
    final inbox = ref.watch(notificationsControllerProvider);
    final first = (user?.name ?? '').trim().split(RegExp(r'\s+')).first;
    void tab(int i) => ref.read(shellTabProvider.notifier).state = i;

    Future<void> refresh() async {
      ref
        ..invalidate(studentClassesProvider)
        ..invalidate(assignmentsProvider(null))
        ..invalidate(sessionPdfsProvider)
        ..invalidate(pastPaperVideosProvider)
        ..invalidate(paperFinderOpenProvider);
      await Future.wait([
        ref
            .read(studentClassesProvider.future)
            .catchError((_) => <StudentClass>[]),
        ref
            .read(assignmentsProvider(null).future)
            .catchError((_) => <Assignment>[]),
        ref.read(notificationsControllerProvider.notifier).load(),
      ]);
    }

    final pdfs = ref.watch(sessionPdfsProvider);
    final papers = ref.watch(pastPaperVideosProvider);
    final kv = ref.read(kvCacheProvider);
    final shapeKey = 'home.shape.${user?.id ?? ''}';
    final shape = HomeShape.parse(kv.getString(shapeKey));

    final noClasses = classes.isLoading && !classes.hasValue;
    final noWork = work.isLoading && !work.hasValue;
    final noInbox = inbox.loading && inbox.items.isEmpty;

    final classList = noClasses
        ? Samples.classes(shape.courses)
        : classes.valueOrNull ?? const <StudentClass>[];
    final items = noWork
        ? [
            ...Samples.work(shape.work),
            if (shape.exam > 0)
              ...Samples.marked(1, grade: shape.exam > 1 ? 'A' : null),
          ]
        : work.valueOrNull ?? const <Assignment>[];
    final upcoming =
        noWork ? Samples.work(shape.work) : newestFirst(items).take(5).toList();
    final notices = noInbox
        ? Samples.notifications(shape.notifications)
        : inbox.items.take(3).toList();

    if (classes.hasValue &&
        work.hasValue &&
        pdfs.hasValue &&
        papers.hasValue &&
        !inbox.loading) {
      final marked =
          newestFirst(items.where((a) => isExam(a) && percentOf(a) != null));
      final now = HomeShape(
        courses: classList.length,
        exam: marked.isEmpty ? 0 : (marked.first.gradeLetter == null ? 1 : 2),
        work: upcoming.length,
        library: (pdfs.value!.isEmpty ? 0 : 1) +
            (papers.value!.isEmpty &&
                    !(ref.watch(paperFinderOpenProvider).valueOrNull ?? false)
                ? 0
                : 1),
        notifications: notices.length,
      ).toString();
      if (now != kv.getString(shapeKey)) kv.setString(shapeKey, now);
    }

    return PageScroll(
      onRefresh: refresh,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrandHero(
              title: first.isEmpty ? 'Welcome back' : 'Welcome back,\n$first',
              subtitle: "Here's what's happening across your course today.",
            ),
            const NoticeBanner(parent: false),
          ],
        ),
        // A lesson taking attendance right now: one tap to check in.
        const CheckinBanner(),
        if (classes.hasError && classList.isEmpty)
          Glass(
            child: ErrorStateView(
              message: 'Your courses could not be loaded.',
              onRetry: () => ref.invalidate(studentClassesProvider),
            ),
          )
        else if (classList.isNotEmpty)
          _CourseCard(course: classList.first, loading: noClasses),
        ResponsiveGrid(
          children: [
            _LatestExamTile(items: items, loading: noWork),
            _ToDoTile(
              items: items,
              loading: noWork,
              onTap: () => tab(2),
            ),
            _VideosTile(
              classes: classList,
              loading: noClasses,
              onTap: () => tab(1),
            ),
            _UnreadTile(
              count: inbox.unreadCount,
              loading: noInbox,
              onTap: () => Navigator.of(context).pushNamed('/notifications'),
            ),
          ],
        ),
        if (classList.isNotEmpty)
          SectionCard(
            title: 'My Courses',
            trailing: ToneChip(
              label: '${classList.length} total',
              tone: context.tokens.info,
              outlined: false,
            ),
            child: Bones(
              loading: noClasses,
              child: Column(
                children: [
                  for (final c in classList) ...[
                    _CourseRow(course: c),
                    if (c != classList.last) const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
        LibraryLinks(expected: shape.library),
        SectionCard(
          title: 'Upcoming Assignments',
          trailing: TextButton(
            onPressed: () => tab(2),
            child: const Text('See all'),
          ),
          child: Bones(
            loading: noWork,
            child: upcoming.isEmpty
                ? const MutedText(
                    'Nothing set yet. New work will show here.',
                    maxLines: 2,
                  )
                : Column(
                    children: [
                      for (final (i, a) in upcoming.indexed) ...[
                        if (i > 0) Divider(color: context.tokens.border),
                        WorkRow(item: a),
                      ],
                    ],
                  ),
          ),
        ),
        if (notices.isNotEmpty)
          SectionCard(
            title: 'Recent Notifications',
            trailing: TextButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed('/notifications'),
              child: const Text('See all'),
            ),
            child: Bones(
              loading: noInbox,
              child: Column(
                children: [for (final n in notices) _NotificationRow(item: n)],
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────────── course card ─────────────────────────────

/// "IGCSE Maths", the board and the sitting, and the months left, beside our
/// mark and the board's (website: `Dashboard.tsx` CourseTile).
class _CourseCard extends ConsumerWidget {
  const _CourseCard({required this.course, required this.loading});
  final StudentClass course;
  final bool loading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    // The board comes from the website's course list; until it answers (or
    // on an older server) the card shows our mark alone.
    final web = ref.watch(webCoursesProvider);
    final webCourses = web.valueOrNull ?? const [];
    final waiting = loading || (web.isLoading && !web.hasValue);
    var board = waiting ? 'edexcel' : '';
    for (final c in webCourses) {
      if (c.id == course.id) board = c.board;
    }
    final sitting = Sitting.parse(course.examBoard);
    final subject = (course.subject ?? '').toLowerCase().startsWith('math')
        ? 'Maths'
        : (course.subject ?? '');
    // The level is its own mark below, not part of the title: course names
    // often carry it already ("AS NC"), which read as "AS AS NC".
    final level = (course.level ?? '').trim();
    final title = subject.trim();
    final months = sitting?.monthsLeft() ?? 0;
    final line = [
      if (boardFullName(board) != null) boardFullName(board)!,
      if (sitting != null) sitting.label,
    ].join(' · ');
    return Glass(
      onTap: waiting
          ? null
          : () => Navigator.of(context).pushNamed('/subjects/${course.id}'),
      child: Bones(
        loading: waiting,
        child: Row(
          children: [
            BoardBadge(board: board),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isEmpty ? course.name : title,
                    style: text.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  MutedText(line.isEmpty ? course.name : line, maxLines: 2),
                  if (level.isNotEmpty || months > 0) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (level.isNotEmpty)
                          ToneChip(
                            label: level.length <= 3 ? '$level Level' : level,
                            tone: t.neutral,
                          ),
                        if (months > 0)
                          ToneChip(
                            label:
                                '$months ${months == 1 ? 'month' : 'months'} to go',
                            tone: t.info,
                            outlined: false,
                          ),
                      ],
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

/// An exam sitting as the server stores it: `june_2027`.
class Sitting {
  const Sitting(this.month, this.year);
  final int month;
  final int year;

  static const _months = [
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  ];

  static Sitting? parse(String? raw) {
    final m = RegExp(r'^([a-z]+)[_\s-]?(\d{4})$')
        .firstMatch((raw ?? '').trim().toLowerCase());
    if (m == null) return null;
    final i = _months.indexWhere((x) => x.startsWith(m.group(1)!));
    if (i < 0) return null;
    return Sitting(i + 1, int.parse(m.group(2)!));
  }

  String get label {
    final name = _months[month - 1];
    return '${name[0].toUpperCase()}${name.substring(1)} $year';
  }

  int monthsLeft([DateTime? now]) {
    final n = now ?? DateTime.now();
    return (year - n.year) * 12 + month - n.month;
  }
}

// ───────────────────────────── fact tiles ─────────────────────────────

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.tone,
    required this.label,
    required this.child,
    this.loading = false,
    this.onTap,
  });

  final bool loading;
  final IconData icon;
  final Tone tone;
  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Glass(
      onTap: loading ? null : onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ToneIcon(icon: icon, tone: tone),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: context.tokens.textSecondary,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Bones(
            loading: loading,
            resize: false,
            child: SizedBox(width: double.infinity, child: child),
          ),
        ],
      ),
    );
  }
}

class _BigNumber extends StatelessWidget {
  const _BigNumber(this.value, this.unit);
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Text.rich(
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
          if (unit.isNotEmpty)
            TextSpan(
              text: ' $unit',
              style: text.titleSmall
                  ?.copyWith(color: context.tokens.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _LatestExamTile extends StatelessWidget {
  const _LatestExamTile({required this.items, required this.loading});
  final List<Assignment> items;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final marked =
        newestFirst(items.where((a) => isExam(a) && percentOf(a) != null));
    final latest = marked.isEmpty ? null : marked.first;
    final before = marked.length > 1 ? percentOf(marked[1]) : null;
    final pct = latest == null ? null : percentOf(latest);
    final change =
        pct != null && before != null ? (pct - before).round() : null;
    final up = (change ?? 0) > 0;
    return _Tile(
      icon: Icons.insights_rounded,
      tone: t.info,
      label: 'Latest exam',
      loading: loading,
      onTap: latest == null
          ? null
          : () => Navigator.of(context).pushNamed('/assignments/${latest.id}'),
      child: latest == null || pct == null
          ? const MutedText('No marked exams yet', maxLines: 2)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ScoreRing(percent: pct, size: 58, stroke: 5),
                    const SizedBox(width: 10),
                    if (change != null && change != 0)
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(
                                  up
                                      ? Icons.arrow_upward_rounded
                                      : Icons.arrow_downward_rounded,
                                  size: 15,
                                  color: up ? t.success.fg : t.danger.fg,
                                ),
                              ),
                              TextSpan(text: '${change.abs()}% on last'),
                            ],
                          ),
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: up ? t.success.fg : t.danger.fg,
                                  ),
                        ),
                      ),
                  ],
                ),
                if (latest.gradeLetter != null) ...[
                  const SizedBox(height: 8),
                  ToneChip(
                    label: 'Grade ${latest.gradeLetter}',
                    tone: t.success,
                    outlined: false,
                  ),
                ],
                const SizedBox(height: 10),
                MutedText(latest.title),
              ],
            ),
    );
  }
}

class _ToDoTile extends StatelessWidget {
  const _ToDoTile({
    required this.items,
    required this.loading,
    required this.onTap,
  });
  final List<Assignment> items;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Homework only: exams have their own place, as on the website.
    final open = items.where((a) => !isExam(a) && !a.isSubmitted).toList();
    final overdue = open.where((a) => a.isOverdue).length;
    final weekEnd = DateTime.now().add(const Duration(days: 7));
    final week = open
        .where(
          (a) => !a.isOverdue && a.dueAt != null && a.dueAt!.isBefore(weekEnd),
        )
        .length;
    return _Tile(
      icon: Icons.assignment_outlined,
      tone: t.warning,
      label: 'To do',
      loading: loading,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BigNumber('${open.length}', 'homework'),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: t.textSecondary),
              children: [
                if (overdue > 0) ...[
                  TextSpan(
                    text: '$overdue overdue',
                    style: TextStyle(
                      color: t.danger.fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const TextSpan(text: ' · '),
                ],
                TextSpan(text: '$week due this week'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideosTile extends StatelessWidget {
  const _VideosTile({
    required this.classes,
    required this.loading,
    required this.onTap,
  });
  final List<StudentClass> classes;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final total = classes.fold<int>(0, (s, c) => s + c.videoTotal);
    final watched = classes.fold<int>(0, (s, c) => s + c.videoWatched);
    return _Tile(
      icon: Icons.play_circle_outline_rounded,
      tone: t.success,
      label: 'Videos',
      loading: loading,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BigNumber('$watched', '/ $total'),
          const SizedBox(height: 4),
          const MutedText('watched'),
          const SizedBox(height: 10),
          ProgressBar(
            value: total == 0 ? 0 : watched / total,
            color: t.success.fg,
          ),
        ],
      ),
    );
  }
}

class _UnreadTile extends StatelessWidget {
  const _UnreadTile({
    required this.count,
    required this.loading,
    required this.onTap,
  });
  final int count;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Tile(
      icon: Icons.notifications_none_rounded,
      tone: context.tokens.danger,
      label: 'Unread',
      loading: loading,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BigNumber('$count', ''),
          const SizedBox(height: 8),
          MutedText(count == 1 ? 'notification' : 'notifications'),
        ],
      ),
    );
  }
}

// ───────────────────────────── rows ─────────────────────────────

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course});
  final StudentClass course;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).pushNamed('/subjects/${course.id}'),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              ToneIcon(
                icon: Icons.menu_book_rounded,
                tone: t.info,
                size: 44,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.name,
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if ((course.teacherName ?? '').isNotEmpty)
                      MutedText(course.teacherName!),
                  ],
                ),
              ),
              if ((course.level ?? '').isNotEmpty) ...[
                const SizedBox(width: 8),
                ToneChip(label: course.level!, tone: t.neutral),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One piece of work: its icon, title, course, due line and status. Shared
/// with the Tasks page.
class WorkRow extends StatelessWidget {
  const WorkRow({super.key, required this.item});
  final Assignment item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final status = WorkStatus.of(context, item);
    final exam = isExam(item);
    final late = status.tone == t.danger;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).pushNamed('/assignments/${item.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            ToneIcon(
              icon:
                  exam ? Icons.fact_check_outlined : Icons.assignment_outlined,
              tone: exam ? t.warning : t.info,
              size: 44,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if ((item.subjectName ?? '').isNotEmpty)
                    MutedText(item.subjectName!),
                  MutedText(dueLine(item), color: late ? t.danger.fg : null),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ToneChip(label: status.label, tone: status.tone),
          ],
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item});
  final NotificationItem item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 7, right: 12),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: item.read ? Colors.transparent : t.primary,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (item.body.isNotEmpty) MutedText(item.body, maxLines: 2),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
