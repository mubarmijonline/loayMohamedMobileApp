import 'package:flutter/material.dart';

import '../../../../core/design/components.dart';
import '../../../../core/design/layout.dart';
import '../../../../core/design/surfaces.dart';
import '../../../../core/design/tokens.dart';
import '../models/progress.dart';

/// The overall mark as the website's score ring, then a tile per course.
class ProgressSummary extends StatelessWidget {
  const ProgressSummary({super.key, required this.report});
  final ProgressReport report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final overall = report.overallPercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (overall != null)
              ScoreRing(percent: overall, size: 84, stroke: 7)
            else
              SizedBox(
                width: 84,
                height: 84,
                child: Center(child: Text('—', style: text.headlineSmall)),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overall', style: text.titleMedium),
                  MutedText(
                    overall == null
                        ? 'No marks yet'
                        : '${overall.toStringAsFixed(1)}% across all courses',
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (report.subjects.isEmpty)
          const MutedText('No subjects yet.')
        else
          ResponsiveGrid(
            phone: 1,
            tablet: 2,
            gap: 10,
            children: [
              for (final s in report.subjects) _SubjectProgressCard(item: s),
            ],
          ),
      ],
    );
  }
}

class _SubjectProgressCard extends StatelessWidget {
  const _SubjectProgressCard({required this.item});
  final SubjectProgress item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final pct = (item.gradePercent ?? 0).clamp(0, 100) / 100;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
              ),
              Text(
                item.gradePercent != null
                    ? '${item.gradePercent!.toStringAsFixed(1)}%'
                    : '—',
                style: text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ProgressBar(value: pct.toDouble(), color: t.primary),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.event_busy_outlined, size: 16, color: t.textSecondary),
              const SizedBox(width: 6),
              MutedText('Absences: ${item.absenceCount}'),
            ],
          ),
        ],
      ),
    );
  }
}
