import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../models/attendance.dart';

class AttendanceSummaryRow extends StatelessWidget {
  const AttendanceSummaryRow({super.key, required this.summary});
  final AttendanceSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: _Chip(label: 'Present', value: summary.present, tone: t.success),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Chip(label: 'Absent', value: summary.absent, tone: t.danger),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Chip(label: 'Late', value: summary.late, tone: t.warning),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Chip(label: 'Total', value: summary.total, tone: t.neutral),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.value, required this.tone});
  final String label;
  final int value;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.line),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: text.titleLarge?.copyWith(
              color: tone.fg,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(label, style: text.labelSmall?.copyWith(color: tone.fg)),
        ],
      ),
    );
  }
}
