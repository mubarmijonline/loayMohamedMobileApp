import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/brand_loader.dart';
import '../../core/design/tokens.dart';
import '../../core/providers.dart';
import '../auth/presentation/auth_motion.dart';

/// A short tour of the main features, once, after the first sign-in on this
/// phone: one for students, one for parents (owner, 2026-12-11). Skippable;
/// remembered per kind of account, so a parent who later signs in as a
/// student still gets the student tour.
final onboardingSeenProvider = StateProvider.family<bool, String>(
  (ref, kind) => ref.read(kvCacheProvider).getBool(_key(kind)),
);

String _key(String kind) => 'onboarding_seen_v1_$kind';

/// On the white discs and button, in either theme: the logo's navy.
const _navy = Color(0xFF143864);

class _Page {
  const _Page(this.icon, this.title, this.body, this.points);
  final IconData icon;
  final String title;
  final String body;
  final List<String> points;
}

const _student = [
  _Page(
    Icons.space_dashboard_rounded,
    'Welcome to your classes',
    'Home shows your courses, what is due and how your last exam went.',
    [
      'Your courses at a glance',
      'What is new and what is due',
      'A countdown to your exams',
    ],
  ),
  _Page(
    Icons.video_library_rounded,
    'Every lesson in one course',
    'Open a course for everything in it, in tabs.',
    [
      'Lesson videos and session PDFs',
      'Past papers and classified questions',
      'Homework and exams',
    ],
  ),
  _Page(
    Icons.play_circle_rounded,
    'Watch your way',
    'Videos pick up where you left off.',
    [
      'Change the speed',
      'Skip 10 seconds back or forward',
      'Jump to a past paper question',
    ],
  ),
  _Page(
    Icons.qr_code_scanner_rounded,
    'Scan and watch, scan and check in',
    'The Library has a QR scanner.',
    [
      'Scan a question in your classified book to watch its solution',
      'Scan the code on your teacher\'s screen to check in to class',
    ],
  ),
  _Page(
    Icons.assignment_turned_in_rounded,
    'Hand in, get it back marked',
    'Homework and exams live in Tasks.',
    [
      'Hand in photos or a PDF from your phone',
      'See your marked paper with your teacher\'s comments',
      'Follow your marks from exam to exam',
    ],
  ),
  _Page(
    Icons.notifications_active_rounded,
    'Never miss a thing',
    'You are told when something needs you.',
    [
      'New lessons, homework and marks',
      'Announcements from Mr. Loay',
      'Light and dark mode in Profile',
    ],
  ),
];

const _parent = [
  _Page(
    Icons.family_restroom_rounded,
    'Your child at a glance',
    'Home shows your child\'s courses, their latest exam and what is due.',
    [
      'Each course your child is in',
      'Their latest mark and grade',
      'What is coming up',
    ],
  ),
  _Page(
    Icons.fact_check_rounded,
    'Exams and marks',
    'Every marked exam, as soon as it is published.',
    [
      'The mark and the grade',
      'The teacher\'s note',
      'How marks change over time',
    ],
  ),
  _Page(
    Icons.assignment_rounded,
    'Homework',
    'See what was handed in, and what was not.',
    ['Handed in, late or missing', 'Marks and feedback', 'What is due next'],
  ),
  _Page(
    Icons.event_available_rounded,
    'Attendance',
    'Every lesson your child should have been at.',
    [
      'Present, late or absent',
      'Tell the school about an absence',
      'Online sessions too',
    ],
  ),
  _Page(
    Icons.description_rounded,
    'Reports and news',
    'Stay in the loop without asking.',
    [
      'Progress reports to download',
      'Notifications when there is news',
      'Your profile and password in the top bar',
    ],
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.parent});

  final bool parent;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pager = PageController();
  int _page = 0;

  List<_Page> get _pages => widget.parent ? _parent : _student;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final kind = widget.parent ? 'parent' : 'student';
    await ref.read(kvCacheProvider).setBool(_key(kind), true);
    ref.read(onboardingSeenProvider(kind).notifier).state = true;
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
    } else {
      _pager.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: AuthBackdrop(
        etched: true,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: t.shadow2,
                      ),
                      child:
                          const BrandIntro(size: 40, colors: LogoColors.light),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Mr. Loay Motawie',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium?.copyWith(
                              color: t.onHero,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'IGCSE • CNISE Mathematics',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                text.bodySmall?.copyWith(color: t.onHeroMuted),
                          ),
                        ],
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: last ? 0 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: TextButton(
                        onPressed: last ? null : _finish,
                        style: TextButton.styleFrom(foregroundColor: t.onHero),
                        child: const Text('Skip'),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pager,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) =>
                      _PageView(page: _pages[i], pager: _pager, index: i),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _pages.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: i == _page ? 26 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: i == _page
                                    ? t.onHero
                                    : t.onHeroMuted.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: _navy,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(27),
                            ),
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              last ? 'Get started' : 'Next',
                              key: ValueKey(last),
                              style: text.titleSmall?.copyWith(
                                color: _navy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One page: the feature's icon floating on a white disc, which moves with
/// the swipe, and the words on a card.
class _PageView extends StatefulWidget {
  const _PageView({
    required this.page,
    required this.pager,
    required this.index,
  });

  final _Page page;
  final PageController pager;
  final int index;

  @override
  State<_PageView> createState() => _PageViewState();
}

class _PageViewState extends State<_PageView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([_float, widget.pager]),
                    builder: (_, child) {
                      final page = widget.pager.hasClients &&
                              widget.pager.position.haveDimensions
                          ? (widget.pager.page ?? 0)
                          : widget.index.toDouble();
                      final off = (page - widget.index).clamp(-1.0, 1.0);
                      final bob = still
                          ? 0.0
                          : math.sin(_float.value * 2 * math.pi) * 8;
                      return Transform.translate(
                        offset: Offset(off * 90, bob),
                        child: Transform.rotate(
                          angle: off * 0.4,
                          child: Opacity(
                            opacity: (1 - off.abs()).clamp(0.0, 1.0),
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: _Orbit(
                      symbols: _symbols[widget.index % _symbols.length],
                      spin: still ? null : _float,
                      child: Container(
                        width: 168,
                        height: 168,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: t.shadow2,
                        ),
                        alignment: Alignment.center,
                        child: Icon(widget.page.icon, size: 78, color: _navy),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    widget.page.title,
                    textAlign: TextAlign.center,
                    style: text.headlineSmall?.copyWith(
                      color: t.onHero,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.page.body,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final p in widget.page.points)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 20,
                                  color: t.onHero,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    p,
                                    style: text.bodyMedium
                                        ?.copyWith(color: t.onHero),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The maths that circles each page's picture: Loay's subject, in his
/// colours.
const _symbols = [
  ['π', 'x²', 'Σ', '√x'],
  ['∫', 'θ', 'Δ', '÷'],
  ['dy/dx', 'π', '∞', 'x²'],
  ['√x', 'Σ', 'θ', '='],
  ['a²+b²', '×', '∫', 'Δ'],
  ['π', '∞', 'dy/dx', '√x'],
];

/// Four symbols on pills, turning slowly round [child] and staying upright.
/// Still when the phone asks for less motion ([spin] null).
class _Orbit extends StatelessWidget {
  const _Orbit({required this.symbols, required this.child, this.spin});

  final List<String> symbols;
  final Widget child;
  final Animation<double>? spin;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const size = 290.0;
    const radius = 122.0;
    Widget orbit(double turn) => Stack(
          alignment: Alignment.center,
          children: [
            // A faint ring the symbols ride on.
            Container(
              width: radius * 2,
              height: radius * 2,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
            ),
            child,
            for (var i = 0; i < symbols.length; i++)
              Transform.translate(
                offset: Offset(
                  math.cos(turn + i * math.pi / 2) * radius,
                  math.sin(turn + i * math.pi / 2) * radius,
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: i.isEven ? Colors.white : const Color(0xFF1074D2),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    symbols[i],
                    style: text.titleMedium?.copyWith(
                      fontFamily: 'GoogleSans',
                      fontWeight: FontWeight.w700,
                      color: i.isEven ? _navy : Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        );
    final s = spin;
    return SizedBox(
      width: size,
      height: size,
      child: s == null
          ? orbit(-math.pi / 4)
          : AnimatedBuilder(
              animation: s,
              // A quarter turn each time the disc bobs: slow and calm.
              builder: (_, __) => orbit(-math.pi / 4 + s.value * math.pi / 2),
            ),
    );
  }
}
