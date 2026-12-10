import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/design/components.dart';
import '../core/design/layout.dart';
import '../core/design/surfaces.dart';
import '../core/design/tokens.dart';
import '../features/assignments/assignments_screen.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/notifications/notifications_controller.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/subjects/subjects_screen.dart';

/// Which tab the student shell shows: 0 Home, 1 Courses, 2 Tasks, 3 Inbox,
/// 4 Profile. A provider so a card on Home can open a tab.
final shellTabProvider = StateProvider<int>((ref) => 0);

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _tabs = [
  _Tab('Home', Icons.home_outlined, Icons.home_rounded),
  _Tab('Courses', Icons.menu_book_outlined, Icons.menu_book_rounded),
  _Tab('Tasks', Icons.assignment_outlined, Icons.assignment_rounded),
  _Tab('Inbox', Icons.notifications_none_rounded,
      Icons.notifications_rounded),
  _Tab('Profile', Icons.person_outline_rounded, Icons.person_rounded),
];

/// The student app's frame, as the website's: a glass top bar with the
/// teacher's name, the bell and the avatar; a glass bottom bar on a phone and
/// a side rail on a tablet. Pages scroll under both bars.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, this.initialIndex = 0});

  /// The tab to open on; see [shellTabProvider].
  final int initialIndex;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _pages = <Widget>[
    DashboardScreen(),
    SubjectsScreen(),
    AssignmentsScreen(),
    NotificationsScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialIndex != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(shellTabProvider.notifier).state = widget.initialIndex;
        }
      });
    }
  }

  void _go(int i) => ref.read(shellTabProvider.notifier).state = i;

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(shellTabProvider);
    final unread = ref.watch(notificationsControllerProvider).unreadCount;
    final tablet = isTablet(context);
    final pages = IndexedStack(index: index, children: _pages);

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: _BrandBar(
        unread: unread,
        onBell: () => _go(3),
        onAvatar: () => _go(4),
      ),
      body: tablet
          ? Row(
              children: [
                _Rail(index: index, unread: unread, onTap: _go),
                Expanded(child: pages),
              ],
            )
          : pages,
      bottomNavigationBar:
          tablet ? null : _BottomBar(index: index, unread: unread, onTap: _go),
    );
  }
}

/// Glass chrome: thicker than a card's glass, with a top-to-bottom wash and a
/// heavier blur, so text scrolling under it reads as passing behind it.
class _Chrome extends StatelessWidget {
  const _Chrome({required this.child, required this.edge});

  final Widget child;

  /// Which side carries the hairline: the bar's bottom, the nav's top.
  final AxisDirection edge;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final plain = solidGlass(context);
    final side = BorderSide(color: t.glassBorder);
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: plain ? t.surface : t.glassSolid,
        gradient: plain
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: t.isDark
                    ? const [Color(0x4D1E3C66), Color(0x4D030A14)]
                    : const [Color(0x6BFFFFFF), Color(0x57D6E5F5)],
              ),
        border: Border(
          bottom: edge == AxisDirection.down ? side : BorderSide.none,
          top: edge == AxisDirection.up ? side : BorderSide.none,
          right: edge == AxisDirection.right ? side : BorderSide.none,
        ),
      ),
      child: child,
    );
    if (plain) return box;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: box,
      ),
    );
  }
}

class _BrandBar extends ConsumerWidget implements PreferredSizeWidget {
  const _BrandBar({
    required this.unread,
    required this.onBell,
    required this.onAvatar,
  });

  final int unread;
  final VoidCallback onBell;
  final VoidCallback onAvatar;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final name = ref.watch(authControllerProvider).user?.name ?? '';
    return _Chrome(
      edge: AxisDirection.down,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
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
                    height: t.isDark ? 32 : 38,
                    semanticLabel: 'Loay',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mr. Loay Motawie',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(height: 1.1),
                      ),
                      Text(
                        'IGCSE • CNISE Mathematics',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall
                            ?.copyWith(color: t.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: unread > 0 ? '$unread unread' : 'Notifications',
                  onPressed: onBell,
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text(unread > 99 ? '99+' : '$unread'),
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                ),
                const SizedBox(width: 2),
                Semantics(
                  button: true,
                  label: 'Profile',
                  child: GestureDetector(
                    onTap: onAvatar,
                    child: AvatarInitials(name: name, size: 38),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.unread,
    required this.onTap,
  });

  final int index;
  final int unread;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return _Chrome(
      edge: AxisDirection.up,
      child: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: onTap,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (var i = 0; i < _tabs.length; i++)
            NavigationDestination(
              label: _tabs[i].label,
              icon: _badged(_tabs[i].icon, i == 3 ? unread : 0),
              selectedIcon: _badged(_tabs[i].selectedIcon, i == 3 ? unread : 0),
            ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.index,
    required this.unread,
    required this.onTap,
  });

  final int index;
  final int unread;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return _Chrome(
      edge: AxisDirection.right,
      child: Padding(
        padding: EdgeInsets.only(top: top + 8),
        child: NavigationRail(
          selectedIndex: index,
          onDestinationSelected: onTap,
          labelType: NavigationRailLabelType.all,
          minWidth: 88,
          groupAlignment: -0.9,
          destinations: [
            for (var i = 0; i < _tabs.length; i++)
              NavigationRailDestination(
                label: Text(_tabs[i].label),
                icon: _badged(_tabs[i].icon, i == 3 ? unread : 0),
                selectedIcon:
                    _badged(_tabs[i].selectedIcon, i == 3 ? unread : 0),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _badged(IconData icon, int count) => Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      child: Icon(icon),
    );
