import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/design/layout.dart';
import '../../../../core/design/surfaces.dart';
import '../../../../core/design/tokens.dart';
import '../models/attendance.dart';

class AttendanceRecordTile extends StatelessWidget {
  const AttendanceRecordTile({super.key, required this.record});
  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dt = record.dateTime;
    final dateLabel = dt != null ? DateFormat('MMM d').format(dt) : record.date;

    final (IconData icon, Tone tone) = switch (record.status) {
      'absent' => (Icons.cancel_rounded, t.danger),
      'late' => (Icons.schedule_rounded, t.warning),
      _ => (Icons.check_circle_rounded, t.success),
    };
    final label = record.status.isEmpty
        ? ''
        : record.status[0].toUpperCase() + record.status.substring(1);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ToneIcon(icon: icon, tone: tone, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.subjectName,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                MutedText(dateLabel),
              ],
            ),
          ),
          ToneChip(label: label, tone: tone),
        ],
      ),
    );
  }
}
