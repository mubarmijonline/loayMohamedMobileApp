import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/layout.dart';
import '../../../../core/design/surfaces.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/l10n/language.dart';
import '../models/quiz.dart';

class QuizCard extends StatelessWidget {
  const QuizCard({super.key, required this.item});
  final Quiz item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final dateLabel =
        item.dueDate != null ? DateFormat('MMM d').format(item.dueDate!) : '—';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          ToneIcon(icon: Icons.fact_check_outlined, tone: t.warning, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: text.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.subject.isNotEmpty) MutedText(item.subject),
                MutedText(dateLabel),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ScoreChip(item: item),
        ],
      ),
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({required this.item});
  final Quiz item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (item.grade != null) {
      return ToneChip(
        label: '${item.grade} / ${item.maxGrade ?? '–'}',
        tone: t.success,
      );
    }
    if (item.status == 'submitted') {
      return ToneChip(label: context.tr('Submitted', 'اتسلم'), tone: t.info);
    }
    // Everything unmarked used to read "Upcoming" — including a quiz the
    // server calls `late`, three weeks past its date. The word the student's
    // own Tasks tab uses for the same quiz.
    if (item.status == 'late' ||
        (item.dueDate?.isBefore(DateTime.now()) ?? false)) {
      return ToneChip(
        label: context.tr('Overdue', 'فات ميعاده'),
        tone: t.danger,
      );
    }
    return ToneChip(label: context.tr('Upcoming', 'لسه جاي'), tone: t.neutral);
  }
}
