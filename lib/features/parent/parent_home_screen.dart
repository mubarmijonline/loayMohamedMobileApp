import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/l10n/language.dart';
import '../../core/utils/legal_links.dart';
import '../auth/domain/student_user.dart';
import '../auth/presentation/auth_controller.dart';
import '../notifications/notice_banner.dart';
import 'portal/samples.dart';
import 'portal/child_screen.dart';
import 'portal/models.dart';
import 'portal/profile_screen.dart';
import 'portal/repository.dart';
import 'portal/widgets.dart';
import '../../core/design/bones.dart';

/// Parent home, as the website's parent portal: a welcome, then each child
/// as a card that opens their page. A parent with details missing fills them
/// in first, as on the website.
class ParentHomeScreen extends ConsumerWidget {
  const ParentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final me = ref.watch(parentMeProvider);
    final mine = me.valueOrNull;
    final name = mine != null && mine.name.trim().isNotEmpty
        ? mine.name
        : (user?.name ?? '');
    final first = name.trim().split(RegExp(r'\s+')).first;

    // The website's children, with their courses; until they arrive (or if
    // the website cannot be reached) the ones the sign-in returned.
    final children = mine?.children ??
        [
          for (final s in user?.linkedStudents ?? const <LinkedStudent>[])
            ParentChild(
              id: s.id,
              name: s.name,
              firstName: s.name.split(' ').first,
              avatarUrl: s.avatarUrl,
              courseLine:
                  s.grade == null ? '' : _formatGrade(context, s.grade!),
            ),
        ];
    final missing = mine?.missing ?? const <String>[];

    // One child: their page is the home; there is nothing to choose. The
    // sign-in already said how many children there are, so it opens at once
    // and fills in, rather than showing the list first and then jumping.
    final waiting = mine == null && me.isLoading;
    if ((mine != null || waiting) && missing.isEmpty && children.length == 1) {
      return ParentChildScreen(child: children.single, home: true);
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const ParentHomeBar(),
      body: PageScroll(
        onRefresh: () async => ref.invalidate(parentMeProvider),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandHero(
                title: first.isEmpty
                    ? context.tr('Parent portal', 'بوابة ولي الأمر')
                    : context.tr('Hello,\n$first', 'أهلاً،\n$first'),
                subtitle: waiting && children.isEmpty
                    ? ''
                    : children.isEmpty
                        ? context.tr(
                            'Your child’s assignments, exams and attendance.',
                            'واجبات ابنك وامتحاناته وحضوره.',
                          )
                        : context.tr(
                            '${children.length} '
                                '${children.length == 1 ? 'child' : 'children'} '
                                'linked to your account.',
                            '${_arChildren(children.length)} بحساب حضرتك.',
                          ),
              ),
              const NoticeBanner(parent: true),
            ],
          ),
          if (mine != null && missing.isNotEmpty)
            SectionCard(
              title: context.tr(
                'Welcome. A few details first',
                'أهلاً بحضرتك. محتاجين شوية بيانات الأول',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MutedText(
                    context.tr(
                      'So the team knows who they are talking to. You can '
                          'change these later in your profile.',
                      'علشان الفريق يعرف بيكلّم مين. وحضرتك تقدر تغيّرها '
                          'بعدين من صفحة حسابي.',
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 14),
                  DetailsForm(
                    me: mine,
                    submitLabel: context.tr('Continue', 'متابعة'),
                    onSaved: () => ref.invalidate(parentMeProvider),
                  ),
                ],
              ),
            )
          else if (children.isEmpty && !waiting)
            Glass(
              child: EmptyState(
                title: context.tr(
                  'No students linked yet',
                  'لسه مفيش طلاب مربوطين بحساب حضرتك',
                ),
                message: context.tr(
                  "Ask the school to link your phone number to your "
                      "child's account.",
                  'ياريت حضرتك تطلب من فريق مستر لؤي يربط رقم موبايلك '
                      'بحساب ابنك.',
                ),
                icon: Icons.family_restroom_rounded,
              ),
            )
          else
            Bones(
              loading: waiting,
              child: ResponsiveGrid(
                phone: 1,
                tablet: 2,
                children: [
                  for (final c
                      in children.isEmpty ? ParentSamples.children : children)
                    _ChildCard(child: c),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The top bar, on glass like the student app's: content scrolls under it.
/// [extra] actions come first (the child page as home adds notifications).
class ParentHomeBar extends ConsumerWidget implements PreferredSizeWidget {
  const ParentHomeBar({super.key, this.extra = const []});

  final List<Widget> extra;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final plain = solidGlass(context);
    final fill = DecoratedBox(
      decoration: BoxDecoration(
        color: plain ? t.surface : t.glassSolid,
        border: Border(bottom: BorderSide(color: t.glassBorder)),
      ),
    );
    return AppBar(
      titleSpacing: 16,
      flexibleSpace: plain
          ? fill
          : ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: fill,
              ),
            ),
      title: Row(
        children: [
          // The website's own mark for each mode.
          const BrandMark(height: 36),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              context.tr('Mr. Loay Motawie', 'مستر لؤي مطاوع'),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        ...extra,
        IconButton(
          tooltip: context.tr('Your profile', 'حسابي'),
          icon: const Icon(Icons.person_outline_rounded),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ParentProfileScreen()),
          ),
        ),
        // Privacy and sign-out in a menu: as icons, four buttons left too
        // little room and cut off Mr. Loay's name.
        PopupMenuButton<String>(
          tooltip: context.tr('More', 'المزيد'),
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (v) {
            if (v == 'language') {
              setParentArabic(ref, !context.isAr);
            } else if (v == 'privacy') {
              LegalLinks.open(context, LegalLinks.privacyPolicy);
            } else if (v == 'signout') {
              // Navigation to the sign-in page is handled centrally.
              ref.read(authControllerProvider.notifier).logout();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'language',
              child: ListTile(
                leading: const Icon(Icons.translate_rounded),
                title: Text(context.isAr ? 'English' : 'العربية'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'privacy',
              child: ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(context.tr('Privacy policy', 'سياسة الخصوصية')),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'signout',
              child: ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: Text(context.tr('Sign out', 'تسجيل الخروج')),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// Formats a raw grade value: "9" → "Grade 9", "Grade 9" → "Grade 9".
String _formatGrade(BuildContext context, String raw) {
  final trimmed = raw.trim();
  if (trimmed.toLowerCase().startsWith('grade')) return trimmed;
  return context.tr('Grade $trimmed', 'الصف $trimmed');
}

/// "1 child", "2 children" in Arabic, with the word for linked after it.
String _arChildren(int n) => switch (n) {
      1 => 'ابن واحد مربوط',
      2 => 'ابنين مربوطين',
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n أبناء مربوطين',
      _ => '$n ابن مربوطين',
    };

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child});
  final ParentChild child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final photo = child.avatarUrl ?? '';
    return Glass(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ParentChildScreen(child: child)),
      ),
      child: Row(
        children: [
          if (photo.startsWith('/'))
            ClipOval(child: PortalThumb(url: photo, width: 56, height: 56))
          else if (photo.isNotEmpty)
            CircleAvatar(radius: 28, backgroundImage: NetworkImage(photo))
          else
            AvatarInitials(name: child.name, size: 56),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  child.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (child.courseLine.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  ToneChip(
                    label: child.courseLine,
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
