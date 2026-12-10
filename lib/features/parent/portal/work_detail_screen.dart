import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/components.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/surfaces.dart';
import '../../../core/design/tokens.dart';
import 'models.dart';
import 'repository.dart';
import 'widgets.dart';

/// One exam or assignment, as the website's parent page: the mark, the
/// teacher's note for the parent, how the class did, question by question,
/// what went well and what to work on, the marked paper and the sheet, and
/// the team's comments.
class ParentWorkDetailScreen extends ConsumerWidget {
  const ParentWorkDetailScreen({
    super.key,
    required this.child,
    required this.workId,
  });
  final ParentChild child;
  final String workId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (child.id, workId);
    final detail = ref.watch(parentWorkDetailProvider(key));
    return ParentPage(
      onRefresh: () async => ref.invalidate(parentWorkDetailProvider(key)),
      children: [
        AsyncSection<WorkDetail>(
          value: detail,
          onRetry: () => ref.invalidate(parentWorkDetailProvider(key)),
          builder: (d) => _Body(child: child, detail: d),
        ),
      ],
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.child, required this.detail});
  final ParentChild child;
  final WorkDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final d = detail;
    final r = d.row;
    final m = d.marking;
    const gap = SizedBox(height: 16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 20,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (r.score != null) MarkRing(score: r.score!, size: 112),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MutedText(
                          [
                            r.isExam ? 'Exam' : 'Assignment',
                            r.guestOf == null
                                ? r.className
                                : 'Sat with ${r.guestOf}',
                          ].where((s) => s.isNotEmpty).join(' · '),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 4),
                        Text(r.title, style: text.headlineSmall),
                        const SizedBox(height: 4),
                        MutedText(
                          [
                            if (r.dueAt != null)
                              'Due ${parentDate(r.dueAt, withDay: true)}',
                            r.submittedAt == null
                                ? 'Not handed in yet.'
                                : 'Handed in ${parentDate(r.submittedAt, withDay: true)}',
                          ].join(' · '),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 8),
                        StatePills(row: r),
                      ],
                    ),
                  ),
                ],
              ),
              if (d.paperUrl != null || d.sheetUrl != null) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (d.paperUrl != null)
                      FilledButton.icon(
                        onPressed: () =>
                            openPortalPdf(context, ref, d.paperUrl!, r.title),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('View paper'),
                      ),
                    if (d.sheetUrl != null)
                      OutlinedButton.icon(
                        onPressed: () => openPortalPdf(
                          context,
                          ref,
                          d.sheetUrl!,
                          'Sheet ${r.title}',
                        ),
                        icon: const Icon(Icons.description_outlined),
                        label: const Text('Open the sheet'),
                      ),
                  ],
                ),
              ],
              if (r.score == null && r.completion != null) ...[
                Divider(height: 28, color: t.border),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.completion!.percent > 0
                            ? '${fmtNum(r.completion!.percent)}% done'
                            : 'Not handed in',
                        style: text.titleSmall,
                      ),
                    ),
                    if (r.completion!.pagesTotal != null &&
                        r.completion!.pagesDone != null)
                      MutedText(
                        '${r.completion!.pagesDone} of '
                        '${r.completion!.pagesTotal} pages',
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ProgressBar(value: (r.completion!.percent / 100).toDouble()),
              ],
              if (!d.released && r.submittedAt != null && r.isExam) ...[
                Divider(height: 28, color: t.border),
                const MutedText(
                  'The mark appears here once the teacher publishes it.',
                  maxLines: 2,
                ),
              ],
            ],
          ),
        ),
        if (d.parentNote.isNotEmpty) ...[
          gap,
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: t.heroGradient),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A note for you',
                      style: text.labelLarge?.copyWith(color: t.onHeroMuted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      d.parentNote,
                      style: text.bodyLarge?.copyWith(
                        color: t.onHero,
                        fontSize: 16,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (d.comparison != null && !d.comparison!.isEmpty) ...[
          gap,
          ComparisonCard(
            comparison: d.comparison!,
            firstName: child.firstName,
          ),
        ],
        if (m != null && m.parts.isNotEmpty) ...[
          gap,
          SectionCard(
            title: 'Question by question',
            child: Column(
              children: [
                for (final (i, p) in m.parts.indexed) ...[
                  if (i > 0) Divider(color: t.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 64,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.label, style: text.titleSmall),
                              MutedText(
                                '${fmtNum(p.awarded)} / ${fmtNum(p.max)}',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (p.topic.isNotEmpty) MutedText(p.topic),
                              if (p.comment.isNotEmpty)
                                Text(p.comment, style: text.bodyMedium),
                              const SizedBox(height: 6),
                              ProgressBar(
                                value: p.max == 0
                                    ? 0
                                    : (p.awarded / p.max).toDouble(),
                                color: percentTone(
                                  context,
                                  p.max == 0 ? 0 : 100 * p.awarded / p.max,
                                ).fg,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (m != null &&
            (m.strengths.isNotEmpty ||
                m.priorities.isNotEmpty ||
                m.target.isNotEmpty)) ...[
          gap,
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            children: [
              if (m.strengths.isNotEmpty)
                SectionCard(
                  title: 'What went well',
                  child: _Bullets(items: m.strengths),
                ),
              if (m.priorities.isNotEmpty || m.target.isNotEmpty)
                SectionCard(
                  title: 'What to work on next',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bullets(items: m.priorities, numbered: true),
                      if (m.target.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        MutedText('Target: ${m.target}', maxLines: 4),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (m == null && d.released && d.feedback.isNotEmpty) ...[
          gap,
          Glass(child: Text(d.feedback, style: text.bodyLarge)),
        ],
        gap,
        SectionCard(
          title: 'Comments from the team',
          child: d.comments.isEmpty
              ? const MutedText('No comments on this one.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, c) in d.comments.indexed) ...[
                      if (i > 0) Divider(color: t.border),
                      _CommentView(comment: c),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets({required this.items, this.numbered = false});
  final List<String> items;
  final bool numbered;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, s) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Text(numbered ? '${i + 1}.' : '•'),
                  ),
                  Expanded(
                    child:
                        Text(s, style: Theme.of(context).textTheme.bodyLarge),
                  ),
                ],
              ),
            ),
        ],
      );
}

class _CommentView extends StatelessWidget {
  const _CommentView({required this.comment});
  final TeamComment comment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: comment.authorName, style: text.titleSmall),
                TextSpan(
                  text: '  ${parentDate(comment.createdAt, withDay: true)}',
                  style: text.bodySmall?.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(comment.text, style: text.bodyLarge),
          for (final r in comment.replies)
            Container(
              margin: const EdgeInsets.only(top: 8, left: 4),
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: t.border, width: 2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.authorName, style: text.labelLarge),
                  Text(r.text, style: text.bodyMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
