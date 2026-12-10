import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/layout.dart';
import '../../../../core/design/surfaces.dart';
import '../../../../core/design/tokens.dart';
import '../models/assignment.dart';

class AssignmentCard extends StatelessWidget {
  const AssignmentCard({super.key, required this.item});
  final Assignment item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dueLabel = item.dueDate != null
        ? 'Due ${DateFormat('MMM d').format(item.dueDate!)}'
        : 'No due date';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          ToneIcon(icon: Icons.assignment_outlined, tone: t.info, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.subject.isNotEmpty) MutedText(item.subject),
                MutedText(dueLabel),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StatusChip(item: item),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.item});
  final Assignment item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    switch (item.status) {
      case 'graded':
        return ToneChip(
          label: '${item.grade ?? '–'} / ${item.maxGrade ?? '–'}',
          tone: t.success,
        );
      case 'submitted':
        return ToneChip(label: 'Submitted', tone: t.info);
      case 'late':
        return ToneChip(label: 'Late', tone: t.danger);
      case 'pending':
      default:
        return ToneChip(label: 'Pending', tone: t.warning);
    }
  }
}
