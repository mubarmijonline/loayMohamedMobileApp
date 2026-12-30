import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../content_player/content_player_screen.dart';
import '../providers.dart' show contentThumbnailProvider;
import 'find_question.dart';
import 'library_models.dart';
import 'library_repository.dart';
import '../../core/design/near_screen.dart';
import '../_shared/samples.dart';

enum _Filter { all, unwatched, watched }

/// Past Paper Videos (website milestone 61): a list of their own, laid out
/// like the lesson videos, with its own progress. A video plays in the
/// app's player, the same one lessons use.
class PastPaperVideosScreen extends ConsumerWidget {
  const PastPaperVideosScreen({super.key, this.classId});

  /// Only this course's videos (from a course page); all when null.
  final String? classId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = (ref.watch(pastPaperVideosProvider).valueOrNull ??
            const <LibraryVideo>[])
        .where((v) => classId == null || v.item.classId == classId)
        .toList();
    final watched = all.where((v) => v.isWatched).length;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        onRefresh: () => refreshPastPapers(ref),
        children: [
          BrandHero(
            title: 'Past Paper Videos',
            subtitle: 'Past paper videos from your enrolled classes.',
            stat: all.isEmpty
                ? null
                : '${all.length} video${all.length == 1 ? '' : 's'}'
                    ' · $watched watched',
          ),
          PastPapersSection(classId: classId),
        ],
      ),
    );
  }
}

/// Pull to refresh for any page showing past paper videos.
Future<void> refreshPastPapers(WidgetRef ref) async {
  ref
    ..invalidate(pastPaperVideosProvider)
    ..invalidate(paperFinderOpenProvider);
  await ref
      .read(pastPaperVideosProvider.future)
      .catchError((_) => <LibraryVideo>[]);
}

/// The past paper videos on their own, for a page, a course tab or the
/// Library: their progress, a filter, search, and the list. With "Find a
/// question" open to the student it is a second tab here, or all there is
/// when their classes have no recordings (website milestone 102).
class PastPapersSection extends ConsumerStatefulWidget {
  const PastPapersSection({super.key, this.classId});

  /// Only this course's videos; all when null.
  final String? classId;

  @override
  ConsumerState<PastPapersSection> createState() => _PastPapersSectionState();
}

class _PastPapersSectionState extends ConsumerState<PastPapersSection> {
  final _search = TextEditingController();
  String _q = '';
  _Filter _filter = _Filter.all;
  bool _finding = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _keep(LibraryVideo v) {
    if (_filter == _Filter.watched && !v.isWatched) return false;
    if (_filter == _Filter.unwatched && v.isWatched) return false;
    final n = _q.trim().toLowerCase();
    if (n.isEmpty) return true;
    final it = v.item;
    return it.title.toLowerCase().contains(n) ||
        (it.className ?? '').toLowerCase().contains(n) ||
        (it.groupTitle ?? '').toLowerCase().contains(n);
  }

  Future<void> _play(LibraryVideo v) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContentPlayerScreen(
          contentId: v.item.id,
          subjectId: v.item.classId ?? widget.classId ?? '',
          title: v.item.title,
        ),
      ),
    );
    // Back from the player: the bars and ticks show the new progress.
    if (mounted) ref.invalidate(pastPaperVideosProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pastPaperVideosProvider);
    // One course's tab lists that course's recordings only.
    final finder = widget.classId == null
        ? ref.watch(paperFinderProvider)
        : const AsyncData(<FoundLevel>[]);
    final levels = finder.valueOrNull ?? const <FoundLevel>[];
    final none = async.valueOrNull?.isEmpty ?? async.hasError;
    final loading = (async.isLoading && !async.hasValue) ||
        (none && finder.isLoading && !finder.hasValue);
    if (levels.isNotEmpty && !loading && (none || _finding)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!none) ...[_tabs(), const SizedBox(height: 16)],
          FindQuestionSection(levels: levels),
        ],
      );
    }
    final all = loading
        ? Samples.papers
        : (async.valueOrNull ?? const <LibraryVideo>[])
            .where(
              (v) => widget.classId == null || v.item.classId == widget.classId,
            )
            .toList();
    final shown = all.where(_keep).toList();
    final shelves = shelve<LibraryVideo>(
      shown,
      course: (v) => v.item.className ?? 'Course',
      topic: (v) {
        final g = v.item.groupTitle ?? '';
        return g == '(Ungrouped)' ? '' : g;
      },
      fallbackTopic: 'Videos',
    );

    final Widget body;
    if (async.hasError && !async.hasValue) {
      body = Glass(
        child: ErrorStateView(
          message: async.error is AppFailure
              ? (async.error! as AppFailure).message
              : 'The past paper videos could not be loaded.',
          onRetry: () => ref.invalidate(pastPaperVideosProvider),
        ),
      );
    } else if (shown.isEmpty) {
      body = Glass(
        child: EmptyState(
          title: all.isEmpty ? 'No past paper videos yet' : 'Nothing matches',
          message: all.isEmpty
              ? 'Past paper walkthroughs your teacher adds will appear here.'
              : 'Try another filter or word.',
          icon: Icons.video_library_outlined,
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, shelf) in shelves.indexed) ...[
            if (i > 0) const SizedBox(height: 16),
            _CourseShelf(shelf: shelf, onPlay: _play),
          ],
        ],
      );
    }

    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (levels.isNotEmpty) ...[_tabs(), const SizedBox(height: 16)],
        if (all.isNotEmpty) ...[
          _Progress(all: all),
          const SizedBox(height: 16),
          SegmentedButton<_Filter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Filter.all, label: Text('All')),
              ButtonSegment(value: _Filter.unwatched, label: Text('Unwatched')),
              ButtonSegment(value: _Filter.watched, label: Text('Watched')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
          const SizedBox(height: 16),
        ],
        if (all.length > 3) ...[
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _q = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search past papers…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _search.clear();
                        _q = '';
                      }),
                    ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        body,
      ],
    );
    return Bones(loading: loading, child: page);
  }

  Widget _tabs() => SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('Videos')),
          ButtonSegment(value: true, label: Text('Past paper question')),
        ],
        selected: {_finding},
        onSelectionChanged: (s) => setState(() => _finding = s.first),
      );
}

/// Their own completion, apart from the lessons' (milestone 61): how much of
/// all past paper video time the student has watched, by the same 90% rule.
class _Progress extends StatelessWidget {
  const _Progress({required this.all});
  final List<LibraryVideo> all;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final percent =
        all.fold<int>(0, (s, v) => s + v.state.percent) / all.length;
    final started =
        all.where((v) => v.state.stage == WatchStage.partWay).length;
    return Glass(
      child: Row(
        children: [
          ScoreRing(percent: percent, size: 64, stroke: 6, color: t.success.fg),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Past paper progress',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                MutedText(
                  '${all.where((v) => v.isWatched).length} of ${all.length} '
                  'watched${started > 0 ? ' · $started part-way' : ''}',
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseShelf extends StatelessWidget {
  const _CourseShelf({required this.shelf, required this.onPlay});
  final Shelf<LibraryVideo> shelf;
  final void Function(LibraryVideo) onPlay;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final all = [for (final topic in shelf.topics) ...topic.items];
    final watched = all.where((v) => v.isWatched).length;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(shelf.course, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Row(
            children: [
              Flexible(
                child: MutedText(
                  '${shelf.topics.length} '
                  'group${shelf.topics.length == 1 ? '' : 's'} · '
                  '${all.length} video${all.length == 1 ? '' : 's'}',
                ),
              ),
              const SizedBox(width: 10),
              ToneChip(
                label: '$watched/${all.length} watched',
                tone: t.info,
              ),
            ],
          ),
          for (final topic in shelf.topics) ...[
            Divider(height: 32, color: t.border),
            _Topic(topic: topic, onPlay: onPlay),
          ],
        ],
      ),
    );
  }
}

class _Topic extends StatelessWidget {
  const _Topic({required this.topic, required this.onPlay});
  final ShelfTopic<LibraryVideo> topic;
  final void Function(LibraryVideo) onPlay;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final watched = topic.items.where((v) => v.isWatched).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.video_library_outlined, color: t.textSecondary),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                topic.title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            ToneChip(
              label: '$watched/${topic.items.length} watched',
              tone: watched == topic.items.length ? t.success : t.info,
              outlined: false,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          phone: 1,
          tablet: 2,
          children: [
            for (final (i, v) in topic.items.indexed)
              _VideoRow(number: i + 1, video: v, onTap: () => onPlay(v)),
          ],
        ),
      ],
    );
  }
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({
    required this.number,
    required this.video,
    required this.onTap,
  });

  final int number;
  final LibraryVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final st = video.state;
    return Semantics(
      button: true,
      label: '$number. ${video.item.title}'
          '${st.label.isEmpty ? '' : ', ${st.label}'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Poster(video: video),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$number. ${video.item.title}',
                      style: text.titleSmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (st.label.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        st.label,
                        style: text.labelMedium?.copyWith(
                          color: st.stage == WatchStage.watched
                              ? t.success.fg
                              : t.warning.fg,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The thumbnail: a letterbox (dark in both modes), the length in the
/// corner, a tick once watched, and a bar along the foot for how far in:
/// amber part-way, green when watched, as the website draws it.
class _Poster extends ConsumerWidget {
  const _Poster({required this.video});
  final LibraryVideo video;

  @override
  Widget build(BuildContext context, WidgetRef ref) => NearScreen(
        // Asks for the picture only when the card is close to the screen.
        builder: (context, near) => near
            ? Consumer(
                builder: (context, ref, _) {
                  final key = (video.item.id, video.item.thumbnailVersion);
                  final picture = ref.watch(contentThumbnailProvider(key));
                  return _body(context, picture.valueOrNull);
                },
              )
            : _body(context, null),
      );

  Widget _body(BuildContext context, Uint8List? bytes) {
    final t = context.tokens;
    final length = video.item.durationLabel;
    final st = video.state;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 136,
        height: 76,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: t.mediaWell),
            if (bytes != null)
              Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
            else
              const Center(
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white54,
                  size: 30,
                ),
              ),
            if (st.stage == WatchStage.watched)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: t.success.fg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check, size: 15, color: t.onTone),
                ),
              ),
            if (length.isNotEmpty)
              Positioned(
                right: 6,
                bottom: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    length,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            if (st.percent > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 4,
                child: Row(
                  children: [
                    Expanded(
                      flex: st.percent,
                      child: ColoredBox(
                        color: st.stage == WatchStage.watched
                            ? t.success.fg
                            : t.warning.fg,
                      ),
                    ),
                    Expanded(
                      flex: 100 - st.percent,
                      child: ColoredBox(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
