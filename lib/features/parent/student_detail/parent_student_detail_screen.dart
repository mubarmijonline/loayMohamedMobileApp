import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_back_button.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../auth/domain/student_user.dart';
import 'providers/assignments_provider.dart';
import 'providers/attendance_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/progress_provider.dart';
import 'providers/quizzes_provider.dart';
import 'widgets/activity_notification_card.dart';
import 'widgets/assignment_card.dart';
import 'widgets/attendance_record_tile.dart';
import 'widgets/attendance_summary_row.dart';
import 'widgets/progress_summary.dart';
import 'widgets/quiz_card.dart';
import 'widgets/section_empty.dart';
import 'widgets/section_error.dart';
import 'widgets/section_loading.dart';

/// Parent → linked-student detail screen. Each of the 5 sections lazy-loads
/// its data only when the parent expands the section.
class ParentStudentDetailScreen extends ConsumerStatefulWidget {
  const ParentStudentDetailScreen({super.key, required this.student});
  final LinkedStudent student;

  @override
  ConsumerState<ParentStudentDetailScreen> createState() =>
      _ParentStudentDetailScreenState();
}

class _ParentStudentDetailScreenState
    extends ConsumerState<ParentStudentDetailScreen> {
  // Track which sections have ever been opened so that pull-to-refresh
  // invalidates only the ones the user actually loaded.
  final Set<int> _loaded = <int>{};

  String get _id => widget.student.id;

  Future<void> _refresh() async {
    for (final i in _loaded) {
      switch (i) {
        case 0:
          ref.invalidate(assignmentsProvider(_id));
          break;
        case 1:
          ref.invalidate(quizzesProvider(_id));
          break;
        case 2:
          ref.invalidate(progressProvider(_id));
          break;
        case 3:
          ref.invalidate(attendanceProvider(_id));
          break;
        case 4:
          ref.invalidate(notificationsProvider(_id));
          break;
      }
    }
    // Give the spinners a chance to render.
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final student = widget.student;
    final grade = student.grade?.trim() ?? '';
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        onRefresh: _refresh,
        gap: 12,
        children: [
          BrandHero(
            title: student.name,
            subtitle: grade.isEmpty
                ? 'Homework, exams, progress and attendance.'
                : (grade.toLowerCase().startsWith('grade')
                    ? grade
                    : 'Grade $grade'),
            stat: 'Tap a section to open it',
          ),
          _LazySection(
            index: 0,
            icon: Icons.assignment_outlined,
            label: 'Homework',
            tone: t.info,
            onOpen: () => _loaded.add(0),
            builder: (ctx) => _AssignmentsBody(studentId: _id),
          ),
          _LazySection(
            index: 1,
            icon: Icons.fact_check_outlined,
            label: 'Quizzes & Exams',
            tone: t.warning,
            onOpen: () => _loaded.add(1),
            builder: (ctx) => _QuizzesBody(studentId: _id),
          ),
          _LazySection(
            index: 2,
            icon: Icons.insights_rounded,
            label: 'Progress Report',
            tone: t.success,
            onOpen: () => _loaded.add(2),
            builder: (ctx) => _ProgressBody(studentId: _id),
          ),
          _LazySection(
            index: 3,
            icon: Icons.event_available_outlined,
            label: 'Attendance',
            tone: t.neutral,
            onOpen: () => _loaded.add(3),
            builder: (ctx) => _AttendanceBody(studentId: _id),
          ),
          _LazySection(
            index: 4,
            icon: Icons.notifications_none_rounded,
            label: 'Activity Feed',
            tone: t.danger,
            onOpen: () => _loaded.add(4),
            builder: (ctx) => _ActivityBody(studentId: _id),
          ),
          const Center(child: MutedText('Pull down to refresh.')),
        ],
      ),
    );
  }
}

// ────────────────────────── Lazy section shell ─────────────────────────────

class _LazySection extends StatefulWidget {
  const _LazySection({
    required this.index,
    required this.icon,
    required this.label,
    required this.tone,
    required this.onOpen,
    required this.builder,
  });

  final int index;
  final IconData icon;
  final String label;
  final Tone tone;
  final VoidCallback onOpen;
  final WidgetBuilder builder;

  @override
  State<_LazySection> createState() => _LazySectionState();
}

class _LazySectionState extends State<_LazySection> {
  bool _open = false;

  void _toggle() {
    setState(() {
      _open = !_open;
      if (_open) widget.onOpen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Glass(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: _toggle,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ToneIcon(icon: widget.icon, tone: widget.tone, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: t.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: widget.builder(context),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────── Section bodies ────────────────────────────────

class _AssignmentsBody extends ConsumerWidget {
  const _AssignmentsBody({required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(assignmentsProvider(studentId));
    return async.when(
      loading: () => const SectionLoading(),
      error: (e, _) => SectionError(
          error: e,
          onRetry: () => ref.invalidate(assignmentsProvider(studentId))),
      data: (items) => items.isEmpty
          ? const SectionEmpty(
              icon: Icons.assignment_outlined, label: 'No assignments yet.')
          : _Rows(children: [for (final a in items) AssignmentCard(item: a)]),
    );
  }
}

class _QuizzesBody extends ConsumerWidget {
  const _QuizzesBody({required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(quizzesProvider(studentId));
    return async.when(
      loading: () => const SectionLoading(),
      error: (e, _) => SectionError(
          error: e, onRetry: () => ref.invalidate(quizzesProvider(studentId))),
      data: (items) => items.isEmpty
          ? const SectionEmpty(
              icon: Icons.quiz_outlined, label: 'No quizzes yet.')
          : _Rows(children: [for (final q in items) QuizCard(item: q)]),
    );
  }
}

class _ProgressBody extends ConsumerWidget {
  const _ProgressBody({required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(progressProvider(studentId));
    return async.when(
      loading: () => const SectionLoading(),
      error: (e, _) => SectionError(
          error: e, onRetry: () => ref.invalidate(progressProvider(studentId))),
      data: (report) => ProgressSummary(report: report),
    );
  }
}

class _AttendanceBody extends ConsumerWidget {
  const _AttendanceBody({required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(attendanceProvider(studentId));
    return async.when(
      loading: () => const SectionLoading(),
      error: (e, _) => SectionError(
          error: e,
          onRetry: () => ref.invalidate(attendanceProvider(studentId))),
      data: (data) {
        if (data.records.isEmpty && data.summary.total == 0) {
          return const SectionEmpty(
              icon: Icons.event_busy_outlined, label: 'No attendance records.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AttendanceSummaryRow(summary: data.summary),
            const SizedBox(height: 12),
            Divider(height: 1, color: context.tokens.border),
            const SizedBox(height: 4),
            ...data.records
                .map((r) => AttendanceRecordTile(record: r))
                .toList(),
          ],
        );
      },
    );
  }
}

class _ActivityBody extends ConsumerWidget {
  const _ActivityBody({required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationsProvider(studentId));
    return async.when(
      loading: () => const SectionLoading(),
      error: (e, _) => SectionError(
          error: e,
          onRetry: () => ref.invalidate(notificationsProvider(studentId))),
      data: (items) => items.isEmpty
          ? const SectionEmpty(
              icon: Icons.notifications_none_rounded, label: 'No activity yet.')
          : Column(
              children: [
                for (final n in items) ...[
                  ActivityNotificationCard(studentId: studentId, item: n),
                  const SizedBox(height: 6),
                ],
              ],
            ),
    );
  }
}

/// Rows split by hairlines, as the website's lists inside a pane.
class _Rows extends StatelessWidget {
  const _Rows({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) Divider(height: 1, color: context.tokens.border),
            c,
          ],
        ],
      );
}
