import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../content_player/qr_clip_player_screen.dart';
import '../content_player/report_clip.dart';
import 'classified.dart';
import '../_shared/samples.dart';

/// Opens a classified question's clip.
void playClassified(
  BuildContext context,
  ClassifiedQuestion q, {
  ClipPlace? place,
}) {
  final code = q.code;
  if (code == null) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => QrClipPlayerScreen(
        code: code,
        title: q.source.isNotEmpty ? q.source : 'Question ${q.n}',
        place: place,
      ),
    ),
  );
}

/// Classified question videos as the website shows them (milestone 76):
/// pick the book, then a topic (chapters in the book's order), then a
/// question as printed; its solution plays. Questions without a clip yet are
/// shown but cannot be opened. A scan button reads the book's printed QR.
class ClassifiedSection extends ConsumerStatefulWidget {
  const ClassifiedSection({super.key, this.showEmpty = true});

  /// Show a "nothing yet" card when there are no videos; off where the
  /// section is simply left out instead (the website's rule).
  final bool showEmpty;

  @override
  ConsumerState<ClassifiedSection> createState() => _ClassifiedSectionState();
}

class _ClassifiedSectionState extends ConsumerState<ClassifiedSection> {
  String? _book;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(classifiedProvider);
    final loading = async.isLoading && !async.hasValue;
    final lib = loading
        ? Samples.classified
        : async.valueOrNull ?? const ClassifiedLibrary();
    if (!lib.hasVideos) {
      if (!widget.showEmpty) return const SizedBox.shrink();
      return const Glass(
        child: EmptyState(
          title: 'No classified videos for your course yet',
          message: 'When your teacher opens them, the videos for your '
              'classified book appear here.',
          icon: Icons.menu_book_rounded,
        ),
      );
    }
    final books = lib.books;
    final current = books.firstWhere(
      (b) => b.book == _book,
      orElse: () => books.firstWhere((b) => b.videos > 0),
    );

    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ToneIcon(icon: Icons.menu_book_rounded, tone: t.info),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Classified question videos',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Scan a QR code',
                    onPressed: () => Navigator.of(context).pushNamed('/scan'),
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              MutedText(
                current.byPaper
                    ? 'Choose an exam and a question to watch its solution.'
                    : current.byPage
                        ? 'Choose a topic and the page of your classified '
                            'book to watch the solution.'
                        : 'Choose a topic and a question from your classified '
                            'book to watch its solution, or scan the QR code '
                            'next to it.',
                maxLines: 3,
              ),
              if (books.length > 1) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in books)
                      ChoiceChip(
                        label: Text(b.title),
                        selected: b.book == current.book,
                        onSelected: b.videos == 0
                            ? null
                            : (_) => setState(() => _book = b.book),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              MutedText(
                '${current.videos} question video'
                '${current.videos == 1 ? '' : 's'} in ${current.title}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (current.byPaper || current.byPage)
          PaperPickers(key: ValueKey(current.book), book: current)
        else
          Glass(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final (i, ch) in current.chapters.indexed)
                  if (ch.topics.isNotEmpty)
                    _Chapter(
                      // A new book opens fresh.
                      key: ValueKey('${current.book}:$i'),
                      book: current.book,
                      index: i,
                      chapter: ch,
                      open:
                          i == current.chapters.indexWhere((c) => c.videos > 0),
                    ),
              ],
            ),
          ),
      ],
    );
    return Bones(loading: loading, child: page);
  }
}

/// A past papers book, as on the website (owner, 2026-12-22): one list picks
/// the exam, the other its question with the topic's name beside the number.
/// An old book without question numbers (owner, 2026-12-24): one list picks
/// the topic with its pages, the other the page with the question's source.
class PaperPickers extends StatefulWidget {
  const PaperPickers({super.key, required this.book, this.onPlay});
  final ClassifiedBook book;

  /// Opens the chosen question's clip; [playClassified] unless a test asks.
  final void Function(ClassifiedQuestion q, ClipPlace place)? onPlay;

  @override
  State<PaperPickers> createState() => _PaperPickersState();
}

class _PaperPickersState extends State<PaperPickers> {
  int? _exam;
  ClipPlace? _place;

  void _play(ClipPlace place) {
    setState(() => _place = place);
    final q = widget.book.chapters[place.chapter].topics[place.topic]
        .questions[place.question];
    final open = widget.onPlay;
    open != null ? open(q, place) : playClassified(context, q, place: place);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final exams = widget.book.chapters;
    final byPage = widget.book.byPage;
    final exam = _exam == null ? null : exams[_exam!];
    final place = _place;
    TextStyle? tone(bool on) => on ? null : TextStyle(color: t.textDisabled);
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: _exam,
            decoration: InputDecoration(labelText: byPage ? 'Topic' : 'Exam'),
            items: [
              for (final (i, e) in exams.indexed)
                DropdownMenuItem(
                  value: i,
                  enabled: e.videos > 0,
                  child: Text(
                    byPage ? '${e.name}, ${e.pages}' : e.name,
                    overflow: TextOverflow.ellipsis,
                    style: tone(e.videos > 0),
                  ),
                ),
            ],
            onChanged: (v) => setState(() {
              _exam = v;
              _place = null;
            }),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<(int, int)>(
            // A new exam starts with no question chosen.
            key: ValueKey(_exam),
            isExpanded: true,
            initialValue: place == null ? null : (place.topic, place.question),
            decoration:
                InputDecoration(labelText: byPage ? 'Page' : 'Question'),
            items: exam == null
                ? null
                : [
                    for (final (i, topic) in exam.topics.indexed)
                      for (final (k, q) in topic.questions.indexed)
                        DropdownMenuItem(
                          value: (i, k),
                          enabled: q.hasVideo,
                          child: Text(
                            '${q.label}  ${byPage ? q.source : topic.name}'
                            '${q.hasVideo ? '' : ' (no video yet)'}',
                            overflow: TextOverflow.ellipsis,
                            style: tone(q.hasVideo),
                          ),
                        ),
                  ],
            onChanged: (v) {
              if (v == null) return;
              _play(
                ClipPlace(
                  book: widget.book.book,
                  chapter: _exam!,
                  topic: v.$1,
                  question: v.$2,
                ),
              );
            },
          ),
          if (place != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _play(place),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Watch the solution'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chapter extends StatelessWidget {
  const _Chapter({
    super.key,
    required this.book,
    required this.index,
    required this.chapter,
    this.open = false,
  });
  final String book;
  final int index;
  final ClassifiedChapter chapter;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final videos = chapter.videos;
    return Theme(
      // No divider lines between open tiles: the glass card is the frame.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        enabled: videos > 0,
        // The first chapter with videos starts open, so questions show at
        // once.
        initiallyExpanded: open,
        tilePadding: const EdgeInsets.symmetric(horizontal: 18),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        title: Text(
          '${index + 1}. ${chapter.name}',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: videos > 0 ? t.text : t.textDisabled,
              ),
        ),
        trailing: ToneChip(
          label: '$videos',
          tone: videos > 0 ? t.info : t.neutral,
          outlined: false,
        ),
        children: [
          for (final (i, topic) in chapter.topics.indexed)
            if (topic.questions.isNotEmpty)
              _Topic(book: book, chapter: index, index: i, topic: topic),
        ],
      ),
    );
  }
}

class _Topic extends StatelessWidget {
  const _Topic({
    required this.book,
    required this.chapter,
    required this.index,
    required this.topic,
  });

  /// Its place in the book, sent with a report of one of its videos.
  final String book;
  final int chapter;
  final int index;
  final ClassifiedTopic topic;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(topic.name, style: text.labelLarge)),
              MutedText('${topic.videos}/${topic.questions.length}'),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, q) in topic.questions.indexed)
                Tooltip(
                  message: q.source.isEmpty ? 'Question ${q.n}' : q.source,
                  child: ActionChip(
                    avatar: Icon(
                      q.hasVideo
                          ? Icons.play_arrow_rounded
                          : Icons.hourglass_empty_rounded,
                      size: 16,
                      color: q.hasVideo ? t.primary : t.textDisabled,
                    ),
                    label: Text('Q${q.n}'),
                    onPressed: q.hasVideo
                        ? () => playClassified(
                              context,
                              q,
                              place: ClipPlace(
                                book: book,
                                chapter: chapter,
                                topic: index,
                                question: i,
                              ),
                            )
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The classified videos on a page of their own.
class ClassifiedScreen extends ConsumerWidget {
  const ClassifiedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          leading: const AppBackButton(onDark: false),
          leadingWidth: 64,
        ),
        body: PageScroll(
          onRefresh: () async {
            ref.invalidate(classifiedProvider);
            await ref.read(classifiedProvider.future);
          },
          children: const [
            BrandHero(
              title: 'Classified videos',
              subtitle: 'The solution to every question in your classified '
                  'book.',
            ),
            ClassifiedSection(),
          ],
        ),
      );
}
