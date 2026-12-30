import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import '../_shared/samples.dart';
import '../content_player/content_player_screen.dart';
import '../providers.dart';
import '../videos/content_library.dart';
import 'classified.dart';
import 'classified_section.dart';
import 'find_question.dart';
import 'library_repository.dart';
import 'past_papers_screen.dart';
import 'session_pdfs_screen.dart';

enum LibraryPart { lessons, pastPapers, classified, pdfs }

/// The student's library, a tab of its own (owner, 2026-12-11: "my library
/// that has all the videos and pdfs ... navigated through easily"): every
/// lesson, past paper video, classified question video and session PDF, one
/// switch away from each other. Past papers and classified videos show only
/// when the student has any, as on the website.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.initial = LibraryPart.lessons});

  final LibraryPart initial;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late LibraryPart _part = widget.initial;

  Future<void> _refresh() async {
    ref
      ..invalidate(contentsProvider)
      ..invalidate(studentClassesProvider)
      ..invalidate(contentSectionsProvider)
      ..invalidate(classifiedProvider);
    await Future.wait([
      ref
          .read(contentSectionsProvider.future)
          .catchError((_) => <ContentSection>[]),
      refreshPastPapers(ref),
      refreshSessionPdfs(ref),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final lessons = (ref.watch(contentSectionsProvider).valueOrNull ?? const [])
        .fold<int>(0, (s, sec) => s + sec.videoCount);
    final papers =
        (ref.watch(pastPaperVideosProvider).valueOrNull ?? const []).length;
    final finder = ref.watch(paperFinderOpenProvider).valueOrNull ?? false;
    final pdfs =
        (ref.watch(sessionPdfsProvider).valueOrNull ?? const []).length;
    final classified =
        ref.watch(classifiedProvider).valueOrNull ?? const ClassifiedLibrary();
    final classifiedCount =
        classified.books.fold<int>(0, (s, b) => s + b.videos);

    // Until all five have answered, the row is drawn with all its tabs.
    final loading = [
      ref.watch(contentSectionsProvider),
      ref.watch(pastPaperVideosProvider),
      ref.watch(sessionPdfsProvider),
      ref.watch(classifiedProvider),
      ref.watch(paperFinderOpenProvider),
    ].any((a) => a.isLoading && !a.hasValue && !a.hasError);

    final parts = <(LibraryPart, String, IconData, int)>[
      (
        LibraryPart.lessons,
        'Lessons',
        Icons.play_circle_outline_rounded,
        lessons
      ),
      if (loading || papers > 0 || finder)
        (
          LibraryPart.pastPapers,
          'Past papers',
          Icons.history_edu_rounded,
          papers
        ),
      if (loading || classified.hasVideos)
        (
          LibraryPart.classified,
          'Classified',
          Icons.menu_book_rounded,
          classifiedCount
        ),
      (LibraryPart.pdfs, 'PDFs', Icons.picture_as_pdf_outlined, pdfs),
    ];
    final part = parts.any((p) => p.$1 == _part) ? _part : LibraryPart.lessons;

    final stat = [
      '$lessons lesson${lessons == 1 ? '' : 's'}',
      if (papers > 0) '$papers past paper${papers == 1 ? '' : 's'}',
      if (pdfs > 0) '$pdfs PDF${pdfs == 1 ? '' : 's'}',
    ].join(' · ');

    return PageScroll(
      onRefresh: _refresh,
      children: [
        BrandHero(
          title: 'Library',
          subtitle: 'Every lesson, past paper, classified video and handout '
              'from your courses.',
          stat: loading ? kStatPending : stat,
        ),
        Row(
          children: [
            Expanded(
              child: Bones(
                loading: loading,
                resize: false,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final p in parts) ...[
                        ChoiceChip(
                          avatar: Icon(
                            p.$3,
                            size: 18,
                            color:
                                p.$1 == part ? t.selectedText : t.textSecondary,
                          ),
                          label: Text(p.$4 > 0 ? '${p.$2} ${p.$4}' : p.$2),
                          selected: p.$1 == part,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _part = p.$1),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (loading || classified.hasVideos)
              IconButton.filledTonal(
                tooltip: 'Scan a QR code',
                onPressed: () => Navigator.of(context).pushNamed('/scan'),
                icon: const Icon(Icons.qr_code_scanner_rounded),
              ),
          ],
        ),
        switch (part) {
          LibraryPart.lessons => const _Lessons(),
          LibraryPart.pastPapers => const PastPapersSection(),
          LibraryPart.classified => const ClassifiedSection(),
          LibraryPart.pdfs => const SessionPdfsSection(),
        },
      ],
    );
  }
}

/// Every lesson of every course, grouped by course and topic as the
/// Videos page groups them.
class _Lessons extends ConsumerWidget {
  const _Lessons();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(contentSectionsProvider);
    Widget page(List<ContentSection> all) => Glass(
          child: ContentLibrary(
            sections: all,
            onOpen: (item) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ContentPlayerScreen(
                  contentId: item.id,
                  subjectId: item.classId ?? '',
                  title: item.title,
                ),
              ),
            ),
            emptyState: const EmptyState(
              title: 'No lessons yet',
              message: 'Videos your teacher publishes for your courses appear '
                  'here.',
              icon: Icons.video_library_outlined,
            ),
          ),
        );
    return Bones(
      loading: sections.isLoading && !sections.hasValue,
      child: sections.when(
        loading: () => page(Samples.sections),
        error: (e, _) => Glass(
          child: ErrorStateView(
            message:
                e is AppFailure ? e.message : 'Lessons could not be loaded.',
            onRetry: () => ref.invalidate(contentSectionsProvider),
          ),
        ),
        data: page,
      ),
    );
  }
}
