import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import '../_shared/samples.dart';
import '../_shared/status.dart';
import '../content_player/content_player_screen.dart';
import '../dashboard/dashboard_screen.dart' show WorkRow;
import '../providers.dart';
import '../videos/content_library.dart';
import '../attendance/checkin_banner.dart';
import '../library/classified.dart';
import '../library/classified_section.dart';
import '../library/library_repository.dart';
import '../library/past_papers_screen.dart';
import '../library/session_pdfs_screen.dart';
import '../../core/design/brand_loader.dart';

enum _Part { videos, pdfs, pastPapers, classified, homework, exams }

/// One course, as the website's course page: a hero with the course and its
/// progress, then a tab each for its videos, session PDFs (owner,
/// 2026-12-11: "the session pdf to have its own tab"), past paper videos and
/// classified question videos (each only when there are any, as the website
/// shows them), homework and exams.
class SubjectDetailScreen extends ConsumerStatefulWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});
  final String subjectId;

  @override
  ConsumerState<SubjectDetailScreen> createState() =>
      _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends ConsumerState<SubjectDetailScreen> {
  _Part _part = _Part.videos;

  String get _id => widget.subjectId;

  StudentClass? _course(List<StudentClass> all) {
    for (final c in all) {
      if (c.id == _id) return c;
    }
    return null;
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(contentsProvider)
      ..invalidate(studentClassesProvider)
      ..invalidate(contentSectionsProvider)
      ..invalidate(assignmentsProvider(null))
      ..invalidate(sessionPdfsProvider)
      ..invalidate(pastPaperVideosProvider)
      ..invalidate(classifiedProvider);
    await ref
        .read(contentSectionsProvider.future)
        .catchError((_) => <ContentSection>[]);
  }

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(studentClassesProvider);
    final course = _course(classesAsync.valueOrNull ?? const []);
    final name = course?.name ?? ref.watch(subjectNameProvider(_id)) ?? '';
    final work = ref.watch(assignmentsProvider(null));
    final mine = (work.valueOrNull ?? const <Assignment>[])
        .where(
          (a) =>
              a.subjectId == _id || (name.isNotEmpty && a.subjectName == name),
        )
        .toList();
    final homework = mine.where((a) => !isExam(a)).toList();
    final exams = mine.where(isExam).toList();

    final pdfs = (ref.watch(sessionPdfsProvider).valueOrNull ?? const [])
        .where((p) => p.classId == _id)
        .length;
    final papers = (ref.watch(pastPaperVideosProvider).valueOrNull ?? const [])
        .where((v) => v.item.classId == _id)
        .length;
    final classified = ref.watch(classifiedProvider).valueOrNull;
    final tabs = <(_Part, String, int?)>[
      (_Part.videos, 'Videos', course?.videoTotal),
      (_Part.pdfs, 'PDFs', pdfs),
      if (papers > 0) (_Part.pastPapers, 'Past papers', papers),
      if (classified?.hasVideos ?? false)
        (_Part.classified, 'Classified', null),
      (_Part.homework, 'Homework', homework.length),
      (_Part.exams, 'Exams', exams.length),
    ];
    final part = tabs.any((t) => t.$1 == _part) ? _part : _Part.videos;

    final stat = course == null
        ? (classesAsync.isLoading ? kStatPending : null)
        : '${course.videoTotal} lessons · ${course.videoWatched} watched';

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        onRefresh: _refresh,
        children: [
          BrandHero(
            title: name.isEmpty ? 'Course' : name,
            subtitle: course?.teacherName ?? 'Mr. Loay Motawie',
            stat: stat,
          ),
          CheckinBanner(classId: _id),
          Bones(
            resize: false,
            loading: (classesAsync.isLoading && !classesAsync.hasValue) ||
                (work.isLoading && !work.hasValue),
            child: _Tabs(
              tabs: tabs,
              selected: part,
              onSelected: (p) => setState(() => _part = p),
            ),
          ),
          switch (part) {
            _Part.videos => _Videos(subjectId: _id, name: name),
            _Part.pdfs => SessionPdfsSection(classId: _id),
            _Part.pastPapers => PastPapersSection(classId: _id),
            _Part.classified => const ClassifiedSection(),
            _Part.homework => _WorkList(
                items: homework,
                loading: work.isLoading,
                empty: 'No homework yet',
              ),
            _Part.exams => _WorkList(
                items: exams,
                loading: work.isLoading,
                empty: 'No exams yet',
              ),
          },
        ],
      ),
    );
  }
}

/// The course's tabs, a row that scrolls sideways on a phone.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<(_Part, String, int?)> tabs;
  final _Part selected;
  final ValueChanged<_Part> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (part, label, count) in tabs) ...[
            ChoiceChip(
              label: Text(
                count != null && count > 0 ? '$label $count' : label,
              ),
              selected: part == selected,
              showCheckmark: false,
              onSelected: (_) => onSelected(part),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _Videos extends ConsumerWidget {
  const _Videos({required this.subjectId, required this.name});
  final String subjectId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(contentSectionsProvider);
    final enrolled = ref.watch(isEnrolledInProvider(subjectId));
    Widget page(List<ContentSection> mine) => Glass(
          child: ContentLibrary(
            sections: mine,
            showClassHeader: false,
            onOpen: (item) => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ContentPlayerScreen(
                  contentId: item.id,
                  subjectId: item.classId ?? subjectId,
                  title: item.title,
                ),
              ),
            ),
            // `/student/content` only returns the student's own classes, so
            // an empty list means either "nothing published" or "not in it".
            emptyState: enrolled
                ? const EmptyState(
                    title: 'No videos yet',
                    message: 'Videos for this course appear here once your '
                        'teacher publishes them.',
                    icon: Icons.video_library_outlined,
                  )
                : _NotEnrolledNotice(subjectId: subjectId),
          ),
        );
    return Bones(
      loading: sections.isLoading && !sections.hasValue,
      child: sections.when(
        loading: () => page(Samples.sections),
        error: (e, _) => Glass(
          child: ErrorStateView(
            message:
                e is AppFailure ? e.message : 'Videos could not be loaded.',
            onRetry: () => ref.invalidate(contentSectionsProvider),
          ),
        ),
        data: (all) => page(
          all
              .where((s) => s.classId == subjectId || s.className == name)
              .toList(),
        ),
      ),
    );
  }
}

class _WorkList extends StatelessWidget {
  const _WorkList({
    required this.items,
    required this.loading,
    required this.empty,
  });

  final List<Assignment> items;
  final bool loading;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final waiting = loading && items.isEmpty;
    if (items.isEmpty && !waiting) {
      return Glass(
        child: EmptyState(
          title: empty,
          message: 'Work for this course appears here when it is set.',
          icon: Icons.assignment_outlined,
        ),
      );
    }
    final sorted = newestFirst(waiting ? Samples.work(4) : items);
    return Bones(
      loading: waiting,
      child: Glass(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          children: [
            for (final (i, a) in sorted.indexed) ...[
              if (i > 0) Divider(color: context.tokens.border),
              WorkRow(item: a),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotEnrolledNotice extends ConsumerStatefulWidget {
  const _NotEnrolledNotice({required this.subjectId});

  final String subjectId;

  @override
  ConsumerState<_NotEnrolledNotice> createState() => _NotEnrolledNoticeState();
}

class _NotEnrolledNoticeState extends ConsumerState<_NotEnrolledNotice> {
  bool _busy = false;
  String? _result;

  Future<void> _request() async {
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      await ref
          .read(studentRepositoryProvider)
          .requestEnrollment(widget.subjectId);
      if (!mounted) return;
      setState(() => _result = 'Request sent. Your teacher will review it.');
      ref.invalidate(enrollmentsProvider);
      ref.invalidate(enrolledSubjectsProvider);
    } catch (e) {
      if (!mounted) return;
      // `already_pending` / `already_enrolled` are informative, not failures.
      final msg = e is AppFailure ? e.message : 'Could not send the request.';
      setState(() => _result = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          ToneIcon(icon: Icons.lock_outline_rounded, tone: t.neutral, size: 56),
          const SizedBox(height: 14),
          Text(
            'You are not in this course yet',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: 6),
          const MutedText(
            'Lessons and videos unlock once your teacher approves you.',
            maxLines: 3,
          ),
          const SizedBox(height: 18),
          if (_result != null)
            Text(
              _result!,
              textAlign: TextAlign.center,
              style: text.labelLarge?.copyWith(color: t.info.fg),
            )
          else
            FilledButton.icon(
              onPressed: _busy ? null : _request,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: BrandLoader(),
                    )
                  : const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Ask to join'),
            ),
        ],
      ),
    );
  }
}
