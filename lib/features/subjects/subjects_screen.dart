import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../_shared/models.dart';
import '../providers.dart';

/// Courses, as the website's: a hero, then a card per course with its
/// progress through homework, exams and videos. A course opens its page.
class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(studentClassesProvider);
    final list = classes.valueOrNull ?? const <StudentClass>[];
    final avg = list.isEmpty
        ? 0
        : (list.fold<num>(0, (s, c) => s + c.completionPercent) / list.length)
            .round();

    Future<void> refresh() async {
      ref.invalidate(studentClassesProvider);
      await ref
          .read(studentClassesProvider.future)
          .catchError((_) => <StudentClass>[]);
    }

    final body = PageScroll(
      onRefresh: refresh,
      children: [
        BrandHero(
          title: 'Courses',
          subtitle: 'Every course you are enrolled in.',
          stat: list.isEmpty
              ? null
              : '${list.length} ${list.length == 1 ? 'course' : 'courses'}'
                  ' · $avg% complete',
        ),
        if (classes.isLoading && list.isEmpty)
          const SkeletonBox(height: 180, radius: 16)
        else if (classes.hasError && list.isEmpty)
          Glass(
            child: ErrorStateView(
              message: 'Your courses could not be loaded.',
              onRetry: () => ref.invalidate(studentClassesProvider),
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
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            children: [for (final c in list) CourseCard(course: c)],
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

/// A course with its progress: completion, then homework, exams and videos.
class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.course});
  final StudentClass course;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final pct = course.completionPercent.toDouble();
    return Glass(
      onTap: () => Navigator.of(context).pushNamed('/subjects/${course.id}'),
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
                    MutedText(course.teacherName ?? 'Mr. Loay Motawie'),
                  ],
                ),
              ),
              if ((course.level ?? '').isNotEmpty) ...[
                const SizedBox(width: 8),
                ToneChip(label: course.level!, tone: t.neutral),
              ],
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
        ],
      ),
    );
  }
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
