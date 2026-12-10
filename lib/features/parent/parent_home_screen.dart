import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/utils/legal_links.dart';
import '../auth/domain/student_user.dart';
import '../auth/presentation/auth_controller.dart';
import 'student_detail/parent_student_detail_screen.dart';

/// Parent home, as the website's parent portal: a welcome, then each linked
/// child as a card that opens their page.
class ParentHomeScreen extends ConsumerWidget {
  const ParentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final user = ref.watch(authControllerProvider).user;
    final students = user?.linkedStudents ?? const <LinkedStudent>[];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            // The mark is navy; on the dark bar it sits on a white tile.
            Container(
              padding: t.isDark ? const EdgeInsets.all(4) : EdgeInsets.zero,
              decoration: BoxDecoration(
                color: t.isDark ? Colors.white : null,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Image.asset(
                'assets/images/loay-logo-128.webp',
                height: t.isDark ? 30 : 36,
                semanticLabel: 'Loay',
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'Mr. Loay Motawie',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Privacy policy',
            icon: const Icon(Icons.privacy_tip_outlined),
            onPressed: () => LegalLinks.open(context, LegalLinks.privacyPolicy),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () {
              ref.read(authControllerProvider.notifier).logout();
              // Navigation to /login is handled centrally in app.dart.
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PageScroll(
        children: [
          BrandHero(
            title: user?.name.isNotEmpty == true
                ? 'Hello,\n${user!.name.trim().split(RegExp(r'\s+')).first}'
                : 'Parent portal',
            subtitle: students.isEmpty
                ? 'Your child’s homework, exams and attendance.'
                : '${students.length} '
                    '${students.length == 1 ? 'child' : 'children'} '
                    'linked to your account.',
          ),
          if (students.isEmpty)
            const Glass(
              child: EmptyState(
                title: 'No students linked yet',
                message: "Ask the school to link your phone number to your "
                    "child's account.",
                icon: Icons.family_restroom_rounded,
              ),
            )
          else
            ResponsiveGrid(
              phone: 1,
              tablet: 2,
              children: [for (final s in students) _StudentCard(student: s)],
            ),
        ],
      ),
    );
  }
}

/// Formats a raw grade value: "9" → "Grade 9", "Grade 9" → "Grade 9".
String _formatGrade(String raw) {
  final trimmed = raw.trim();
  if (trimmed.toLowerCase().startsWith('grade')) return trimmed;
  return 'Grade $trimmed';
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student});
  final LinkedStudent student;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasPhoto = student.avatarUrl?.isNotEmpty ?? false;
    return Glass(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ParentStudentDetailScreen(student: student),
        ),
      ),
      child: Row(
        children: [
          if (hasPhoto)
            CircleAvatar(
              radius: 28,
              backgroundImage: NetworkImage(student.avatarUrl!),
            )
          else
            AvatarInitials(name: student.name, size: 56),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (student.grade?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 6),
                  ToneChip(
                    label: _formatGrade(student.grade!),
                    tone: t.info,
                    outlined: false,
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: t.textDisabled),
        ],
      ),
    );
  }
}
