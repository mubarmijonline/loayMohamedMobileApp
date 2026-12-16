import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../_shared/models.dart';
import '../_shared/samples.dart';
import '../providers.dart';
import 'web_courses.dart';

/// Courses, as the website's: a hero, then a card per course with its
/// progress through homework, exams, videos and past paper videos. A course
/// registered for and not yet approved shows, but does not open.
class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final web = ref.watch(webCoursesProvider);
    // The website's list when the server has the bridge; today's app list
    // (no board, no awaiting courses) otherwise, so nothing breaks before it.
    final fallback = web.hasError ? ref.watch(studentClassesProvider) : null;
    final real = web.valueOrNull ??
        [
          for (final c in fallback?.valueOrNull ?? const <StudentClass>[])
            _fromApp(c),
        ];
    final loading =
        (web.isLoading || (fallback?.isLoading ?? false)) && real.isEmpty;
    final list = loading ? Samples.courses : real;
    final failed = web.hasError && (fallback?.hasError ?? false);
    final mine = list.where((c) => !c.awaitingApproval).toList();
    final avg = mine.isEmpty
        ? 0
        : (mine.fold<int>(0, (s, c) => s + c.completionPercent) / mine.length)
            .round();

    Future<void> refresh() async {
      ref
        ..invalidate(webCoursesProvider)
        ..invalidate(studentClassesProvider);
      await ref
          .read(webCoursesProvider.future)
          .catchError((_) => <WebCourse>[]);
    }

    final body = PageScroll(
      onRefresh: refresh,
      children: [
        BrandHero(
          title: 'Courses',
          subtitle: 'Every course you are enrolled in.',
          stat: loading
              ? kStatPending
              : mine.isEmpty
                  ? null
                  : '${mine.length} ${mine.length == 1 ? 'course' : 'courses'}'
                      ' · $avg% complete',
        ),
        if (failed && list.isEmpty)
          Glass(
            child: ErrorStateView(
              message: 'Your courses could not be loaded.',
              onRetry: () => ref
                ..invalidate(webCoursesProvider)
                ..invalidate(studentClassesProvider),
            ),
          )
        else if (list.isEmpty)
          const Glass(
            child: EmptyState(
              title: 'No courses yet',
              message: 'Ask your teacher to add you to a course. It will '
                  'show here as soon as you are in.',
              icon: Icons.menu_book_rounded,
            ),
          )
        else
          Bones(
            loading: loading,
            child: ResponsiveGrid(
              phone: 1,
              tablet: 2,
              children: [
                for (final c in list)
                  c.awaitingApproval
                      ? AwaitingCourseCard(course: c)
                      : CourseCard(course: c),
              ],
            ),
          ),
      ],
    );

    // Opened on its own (a push notification), not as a tab.
    final standalone = ModalRoute.of(context)?.canPop ?? false;
    if (!standalone) return body;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Courses')),
      body: body,
    );
  }
}

WebCourse _fromApp(StudentClass c) => WebCourse(
      id: c.id,
      name: c.name,
      level: c.level ?? '',
      subject: c.subject ?? '',
      teacherName: c.teacherName ?? '',
      examBoard: c.examBoard ?? '',
      isActive: c.isActive,
      homeworkDone: c.homeworkDone,
      homeworkTotal: c.homeworkTotal,
      quizDone: c.quizDone,
      quizTotal: c.quizTotal,
      videoWatched: c.videoWatched,
      videoTotal: c.videoTotal,
      completionPercent: c.completionPercent.round(),
    );

String _byline(WebCourse c) => [
      c.teacherName.isEmpty ? 'Mr. Loay Motawie' : c.teacherName,
      c.level.isNotEmpty
          ? c.level
          : (c.examBoard.isNotEmpty ? c.examBoard : 'Course'),
    ].join(' · ');

/// A course with its progress: completion, then homework, exams, videos and
/// (as a completion of its own) past paper videos.
class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.course});
  final WebCourse course;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final closed = !course.isActive;
    final pct = course.completionPercent.toDouble();
    final board = course.boardName;
    return Opacity(
      opacity: closed ? 0.72 : 1,
      child: Glass(
        onTap: closed
            ? null
            : () => Navigator.of(context).pushNamed('/subjects/${course.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ToneIcon(icon: Icons.menu_book_rounded, tone: t.info, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.name,
                        style: text.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      MutedText(closed ? 'Course closed' : _byline(course)),
                      if (board != null) ...[
                        const SizedBox(height: 4),
                        MutedText(board),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ToneChip(
                  label: closed
                      ? 'Closed'
                      : (course.pendingTasks > 0
                          ? '${course.pendingTasks} pending'
                          : 'No tasks'),
                  tone: closed
                      ? t.danger
                      : (course.pendingTasks > 0 ? t.warning : t.neutral),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ProgressBar(value: pct / 100, color: t.primary),
                ),
                const SizedBox(width: 12),
                Text(
                  '${pct.round()}%',
                  style: text.labelLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _Stat(
                  icon: Icons.assignment_outlined,
                  tone: t.info,
                  label: 'Homework',
                  done: course.homeworkDone,
                  total: course.homeworkTotal,
                ),
                _Stat(
                  icon: Icons.fact_check_outlined,
                  tone: t.warning,
                  label: 'Exams',
                  done: course.quizDone,
                  total: course.quizTotal,
                ),
                _Stat(
                  icon: Icons.play_circle_outline_rounded,
                  tone: t.success,
                  label: 'Videos',
                  done: course.videoWatched,
                  total: course.videoTotal,
                ),
              ],
            ),
            if (course.videoInProgress > 0) ...[
              const SizedBox(height: 8),
              MutedText(
                '${course.videoInProgress} '
                '${course.videoInProgress == 1 ? 'video' : 'videos'} in progress',
              ),
            ],
            if (course.pastPaperTotal > 0) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text('Past Paper Videos', style: text.titleSmall),
                  ),
                  MutedText(
                    '${course.pastPaperWatched} / ${course.pastPaperTotal}',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ProgressBar(
                value: course.pastPaperPercent / 100,
                color: t.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A course registered for through the class form and not yet approved: the
/// website's words, a dashed amber edge, and no way in until it opens.
class AwaitingCourseCard extends StatelessWidget {
  const AwaitingCourseCard({super.key, required this.course});
  final WebCourse course;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final at = course.registeredAt?.toLocal();
    final when = at == null ? '' : DateFormat('d MMM').format(at);
    return CustomPaint(
      foregroundPainter: _DashedBorder(color: t.warning.line, radius: 16),
      child: Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ToneIcon(
                  icon: Icons.hourglass_top_rounded,
                  tone: t.warning,
                  size: 48,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.name,
                        style: text.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      MutedText(_byline(course)),
                      const SizedBox(height: 8),
                      // Under the name, not beside it: beside it squeezed
                      // the course name to a couple of words on a phone.
                      ToneChip(
                        label: 'Awaiting approval',
                        tone: t.warning,
                        outlined: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            MutedText(
              '${when.isNotEmpty ? 'You registered on $when. ' : 'You registered for this course. '}'
              'The team will confirm your place, and the course opens here '
              'once it is approved.',
              maxLines: 4,
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius;
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.tone,
    required this.label,
    required this.done,
    required this.total,
  });

  final IconData icon;
  final Tone tone;
  final String label;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Row(
        children: [
          Icon(icon, size: 18, color: tone.fg),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$done/$total',
                  style: text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                MutedText(label),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
