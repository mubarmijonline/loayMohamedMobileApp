import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/bones.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../_shared/samples.dart';
import 'find_question.dart';
import 'library_models.dart';
import 'library_repository.dart';

/// "Your library": handouts and past paper videos, each opening its page.
/// Shown only when there is something in it, as the website shows these
/// only when a student has any. [classId] limits it to one course.
class LibraryLinks extends ConsumerWidget {
  const LibraryLinks({super.key, this.classId, this.expected = 0});

  final String? classId;

  /// How many of the two links to draw as loading shapes until the answer is
  /// in (Home remembers it); none means nothing is drawn until then.
  final int expected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    bool mine(String? id) => classId == null || id == classId;
    final pdfsAsync = ref.watch(sessionPdfsProvider);
    final videosAsync = ref.watch(pastPaperVideosProvider);
    final loading = expected > 0 &&
        ((pdfsAsync.isLoading && !pdfsAsync.hasValue) ||
            (videosAsync.isLoading && !videosAsync.hasValue));
    final pdfs = loading
        ? 12
        : (pdfsAsync.valueOrNull ?? const [])
            .where((p) => mine(p.classId))
            .length;
    final videos = loading
        ? (expected > 1 ? Samples.papers : const <LibraryVideo>[])
        : (videosAsync.valueOrNull ?? const <LibraryVideo>[])
            .where((v) => mine(v.item.classId))
            .toList();
    // "Past paper question" opens the page to a student with no recordings too.
    final finder = classId == null &&
        (ref.watch(paperFinderOpenProvider).valueOrNull ?? false);
    final papers = videos.isNotEmpty || finder;
    if (pdfs == 0 && !papers) return const SizedBox.shrink();
    final watched = videos.where((v) => v.isWatched).length;
    final query = classId == null ? '' : '?class=$classId';

    Widget link({
      required IconData icon,
      required Tone tone,
      required String title,
      required String detail,
      required String route,
    }) =>
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).pushNamed('$route$query'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ToneIcon(icon: icon, tone: tone, size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      MutedText(detail),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: t.textSecondary),
              ],
            ),
          ),
        );

    return SectionCard(
      title: 'Your library',
      child: Bones(
        loading: loading,
        child: Column(
          children: [
            if (pdfs > 0)
              link(
                icon: Icons.picture_as_pdf_outlined,
                tone: t.danger,
                title: 'Session PDFs',
                detail: '$pdfs ${pdfs == 1 ? 'handout' : 'handouts'}',
                route: '/pdfs',
              ),
            if (pdfs > 0 && papers) Divider(color: t.border),
            if (papers)
              link(
                icon: Icons.history_edu_rounded,
                tone: t.warning,
                title: 'Past paper videos',
                detail: videos.isEmpty
                    ? 'Past paper question'
                    : '$watched of ${videos.length} watched',
                route: '/past-papers',
              ),
          ],
        ),
      ),
    );
  }
}
