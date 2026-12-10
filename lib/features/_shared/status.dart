import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/tokens.dart';
import 'models.dart';

/// How a piece of work is labelled and coloured, the website's way
/// (`StatusChips.tsx`): amber to do, red overdue, blue handed in, green
/// marked. One place, so Home, Tasks and the detail page always agree.
class WorkStatus {
  const WorkStatus(this.label, this.tone);
  final String label;
  final Tone tone;

  static WorkStatus of(BuildContext context, Assignment a) {
    final t = context.tokens;
    if (a.isGraded && a.visibleGrade != null) {
      return WorkStatus('Graded', t.success);
    }
    if (a.awaitingRelease) return WorkStatus('Being marked', t.info);
    if (a.isSubmitted) return WorkStatus('Handed in', t.info);
    if (a.isOverdue) return WorkStatus('Overdue', t.danger);
    return WorkStatus('To do', t.warning);
  }
}

bool isExam(Assignment a) => a.type == 'quiz';

/// The mark as a percentage, when one is visible.
double? percentOf(Assignment a) {
  final g = a.visibleGrade;
  final m = a.maxScore;
  if (g == null || m == null || m == 0) return null;
  return g / m * 100;
}

/// "Due Sat, Dec 12 · in 2 days", "Due Wed, Dec 9 · overdue".
String dueLine(Assignment a, {DateTime? now}) {
  final due = a.dueAt?.toLocal();
  if (due == null) return 'No due date';
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final days = DateUtils.dateOnly(due).difference(today).inDays;
  final when = DateFormat('EEE, MMM d').format(due);
  if (a.isSubmitted) return 'Due $when';
  if (days < 0) return 'Due $when · overdue';
  if (days == 0) return 'Due $when · today';
  if (days == 1) return 'Due $when · tomorrow';
  if (days < 14) return 'Due $when · in $days days';
  return 'Due $when';
}

/// Newest first by due date, then by when it was set.
List<Assignment> newestFirst(Iterable<Assignment> items) {
  final list = items.toList();
  DateTime key(Assignment a) =>
      a.dueAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
  list.sort((a, b) => key(b).compareTo(key(a)));
  return list;
}
