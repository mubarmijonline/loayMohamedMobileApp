import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/bones.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import '../../../core/l10n/language.dart';
import 'models.dart';
import 'repository.dart';
import 'samples.dart';
import 'widgets.dart';

enum LearningTab { videos, pastPapers, pdfs, sheets, reports }

/// Learning, as the website's: the lessons the child watched (and how
/// much), the past paper videos, the session PDFs and sheets the parent can
/// open, and the reports.
class ParentLearningScreen extends ConsumerStatefulWidget {
  const ParentLearningScreen({
    super.key,
    required this.child,
    this.course,
    this.tab = LearningTab.videos,
  });
  final ParentChild child;
  final String? course;
  final LearningTab tab;

  @override
  ConsumerState<ParentLearningScreen> createState() =>
      _ParentLearningScreenState();
}

class _ParentLearningScreenState extends ConsumerState<ParentLearningScreen> {
  late LearningTab _tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    final view = (widget.child.id, widget.course);
    final data = ref.watch(parentLearningProvider(view));
    return ParentPage(
      onRefresh: () async => ref.invalidate(parentLearningProvider(view)),
      children: [
        BrandHero(
          title: context.tr('Learning', 'المحتوى'),
          subtitle: widget.child.name,
          portrait: false,
        ),
        AsyncSection<Learning>(
          sample: ParentSamples.learning,
          value: data,
          onRetry: () => ref.invalidate(parentLearningProvider(view)),
          builder: (l) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (tab, label) in [
                      (
                        LearningTab.videos,
                        context.tr(
                          'Videos (${l.lessons.length})',
                          'الفيديوهات (${l.lessons.length})',
                        ),
                      ),
                      if (l.pastPapers.isNotEmpty)
                        (
                          LearningTab.pastPapers,
                          context.tr(
                            'Past Paper Videos (${l.pastPapers.length})',
                            'فيديوهات الامتحانات السابقة '
                                '(${l.pastPapers.length})',
                          ),
                        ),
                      (
                        LearningTab.pdfs,
                        context.tr(
                          'Session PDFs (${l.sessionPdfs.length})',
                          'ملفات الحصص (${l.sessionPdfs.length})',
                        ),
                      ),
                      (
                        LearningTab.sheets,
                        context.tr(
                          'Sheets (${l.sheets.length})',
                          'الشيتات (${l.sheets.length})',
                        ),
                      ),
                      (LearningTab.reports, context.tr('Reports', 'التقارير')),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _tab == tab,
                          onSelected: (_) => setState(() => _tab = tab),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              switch (_tab) {
                LearningTab.videos => _Lessons(
                    lessons: l.lessons,
                    empty: context.tr('No lessons yet.', 'لسه مفيش دروس.'),
                  ),
                LearningTab.pastPapers => _Lessons(
                    lessons: l.pastPapers,
                    empty: context.tr(
                      'No past paper videos yet.',
                      'لسه مفيش فيديوهات امتحانات سابقة.',
                    ),
                  ),
                LearningTab.pdfs => SectionCard(
                    title: context.tr('Session PDFs', 'ملفات الحصص'),
                    trailing: ToneChip(
                      label: context.tr(
                        '${widget.child.firstName} can read these',
                        'متاحة لـ${widget.child.firstName} كمان',
                      ),
                      tone: context.tokens.info,
                      outlined: false,
                    ),
                    child: l.sessionPdfs.isEmpty
                        ? MutedText(
                            context.tr(
                              'No session PDFs yet.',
                              'لسه مفيش ملفات للحصص.',
                            ),
                          )
                        : ResponsiveGrid(
                            phone: 2,
                            tablet: 4,
                            children: [
                              for (final p in l.sessionPdfs) _PdfTile(file: p),
                            ],
                          ),
                  ),
                LearningTab.sheets => SectionCard(
                    title: context.tr('Sheets', 'الشيتات'),
                    child: l.sheets.isEmpty
                        ? MutedText(
                            context.tr('No sheets yet.', 'لسه مفيش شيتات.'),
                          )
                        : Column(
                            children: [
                              for (final s in l.sheets)
                                FileRow(file: s, dueLabel: true),
                            ],
                          ),
                  ),
                LearningTab.reports => ReportsCard(
                    childId: widget.child.id,
                    classId: widget.course,
                  ),
              },
            ],
          ),
        ),
      ],
    );
  }
}

class _Lessons extends StatelessWidget {
  const _Lessons({required this.lessons, required this.empty});
  final List<Lesson> lessons;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (lessons.isEmpty) return Glass(child: MutedText(empty));
    // Folded by course and folder, in the server's order.
    final groups = <String, List<Lesson>>{};
    for (final l in lessons) {
      final key = [l.className, l.group].where((s) => s.isNotEmpty).join(' · ');
      groups.putIfAbsent(key, () => []).add(l);
    }
    return Column(
      children: [
        for (final e in groups.entries) ...[
          SectionCard(
            title: e.key.isEmpty ? context.tr('Videos', 'الفيديوهات') : e.key,
            trailing: MutedText(
              '${e.value.where((l) => l.watched).length}/${e.value.length}',
            ),
            child: ResponsiveGrid(
              phone: 1,
              tablet: 2,
              gap: 4,
              children: [for (final l in e.value) LessonRow(lesson: l)],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

/// A lesson: thumbnail with how much is watched along its foot, length,
/// when last watched, and Watched / part watched / not started.
class LessonRow extends StatelessWidget {
  const LessonRow({super.key, required this.lesson});
  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = lesson;
    final minutes = (l.durationSeconds / 60).round().clamp(1, 1 << 30);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Stack(
            children: [
              PortalThumb(url: l.thumbnailUrl, width: 112, height: 63),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 4,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(12),
                  ),
                  child: LinearProgressIndicator(
                    value: isBones(context)
                        ? 0
                        : (l.percent / 100).clamp(0, 1).toDouble(),
                    backgroundColor: Colors.black38,
                    valueColor: AlwaysStoppedAnimation(
                      l.watched ? t.success.fg : t.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.title,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                MutedText(
                  [
                    if (l.durationSeconds > 0)
                      context.tr('$minutes min', _arMinutes(minutes)),
                    if (l.lastWatchedAt != null)
                      context.tr(
                        'Last watched ${parentDate(l.lastWatchedAt)}',
                        'آخر مشاهدة ${parentDate(l.lastWatchedAt)}',
                      ),
                  ].join(' · '),
                ),
                const SizedBox(height: 4),
                if (l.watched)
                  ToneChip(
                    label: context.tr('Watched', 'اتشاف'),
                    tone: t.success,
                    outlined: false,
                  )
                else if (l.percent > 0)
                  ToneChip(
                    label: context.tr(
                      'Partially watched · ${fmtNum(l.percent)}%',
                      'اتشاف جزء منه · \u2066${fmtNum(l.percent)}%\u2069',
                    ),
                    tone: t.info,
                    outlined: false,
                  )
                else
                  ToneChip(
                    label: context.tr('Not started', 'لسه ما اتشافش'),
                    tone: t.neutral,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A PDF or sheet to open.
class FileRow extends ConsumerWidget {
  const FileRow({super.key, required this.file, this.dueLabel = false});
  final PortalFile file;

  /// Sheets carry a due date; PDFs the day they were added.
  final bool dueLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final when = file.at == null
        ? ''
        : dueLabel
            ? context.tr(
                'Due ${parentDate(file.at)}',
                'آخر ميعاد ${parentDate(file.at)}',
              )
            : parentDate(file.at);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openPortalPdf(context, ref, file.fileUrl, file.title),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            ToneIcon(
              icon: Icons.description_outlined,
              tone: t.info,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  MutedText(
                    [file.className, when]
                        .where((s) => s.isNotEmpty)
                        .join(' · '),
                  ),
                ],
              ),
            ),
            Text(
              context.tr('View', 'عرض'),
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: t.primary),
            ),
          ],
        ),
      ),
    );
  }
}

class _PdfTile extends ConsumerWidget {
  const _PdfTile({required this.file});
  final PortalFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => openPortalPdf(context, ref, file.fileUrl, file.title),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: LayoutBuilder(
                builder: (_, c) => PortalThumb(
                  url: file.thumbnailUrl,
                  width: c.maxWidth,
                  height: c.maxHeight,
                  fallback: Icons.picture_as_pdf_outlined,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              file.title,
              style: Theme.of(context).textTheme.titleSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            MutedText(
              [file.className, parentDate(file.at)]
                  .where((s) => s.isNotEmpty)
                  .join(' · '),
            ),
          ],
        ),
      );
}

/// "12 min" in Arabic: دقيقة، دقيقتين، 3 دقايق، 11 دقيقة.
String _arMinutes(int n) => switch (n) {
      1 => 'دقيقة',
      2 => 'دقيقتين',
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n دقايق',
      _ => '$n دقيقة',
    };
