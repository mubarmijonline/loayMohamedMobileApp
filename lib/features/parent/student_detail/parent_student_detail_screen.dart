import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/student_user.dart';
import '../portal/child_screen.dart';
import '../portal/models.dart';
import '../portal/repository.dart';

/// A linked child from the sign-in, opened on the website-backed child page
/// (`ParentChildScreen`). The website's own record of the child (courses,
/// assistants) is used as soon as it arrives; until then, the sign-in's.
class ParentStudentDetailScreen extends ConsumerWidget {
  const ParentStudentDetailScreen({super.key, required this.student});
  final LinkedStudent student;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(parentMeProvider).valueOrNull;
    ParentChild? found;
    for (final c in me?.children ?? const <ParentChild>[]) {
      if (c.id == student.id) found = c;
    }
    final child = found ??
        ParentChild(
          id: student.id,
          name: student.name,
          firstName: student.name.split(' ').first,
          avatarUrl: student.avatarUrl,
        );
    return ParentChildScreen(key: ValueKey(found != null), child: child);
  }
}
