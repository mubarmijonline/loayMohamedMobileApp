import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/brand_loader.dart';
import '../../core/design/tokens.dart';
import '../../core/providers.dart';

/// A short tour of the main features, once, after the first sign-in on this
/// phone: one for students, one for parents (owner, 2026-12-11). Skippable;
/// remembered per kind of account, so a parent who later signs in as a
/// student still gets the student tour.
///
/// Students get a calm dark page with one large maths symbol drifting
/// behind; parents a plain page in the app's colours (owner: "calmer and
/// cooler for students, simpler for parents").
final onboardingSeenProvider = StateProvider.family<bool, String>(
  (ref, kind) => ref.read(kvCacheProvider).getBool(_key(kind)),
);

String _key(String kind) => 'onboarding_seen_v1_$kind';

const _navy = Color(0xFF143864);
const _blue = Color(0xFF1074D2);
const _sky = Color(0xFF7DB9F5);

class _Page {
  const _Page(this.icon, this.title, this.body,
      {this.points = const [], this.symbol = ''});
  final IconData icon;
  final String title;
  final String body;
  final List<String> points;
  final String symbol;
}

const _student = [
  _Page(
    Icons.space_dashboard_rounded,
    'Your classes, in one place',
    'Home shows your courses, what is due and how your last exam went.',
    points: ['What is new and what is due', 'A countdown to your exams'],
    symbol: 'π',
  ),
  _Page(
    Icons.play_circle_rounded,
    'Every lesson, ready to watch',
    'Videos, session PDFs, past papers and classified questions, by course.',
    points: [
      'Picks up where you left off',
      'Change the speed, skip 10 seconds'
    ],
    symbol: '∫',
  ),
  _Page(
    Icons.qr_code_scanner_rounded,
    'Scan it',
    'The scanner in the Library does two things.',
    points: [
      'A question in your classified book: watch its solution',
      'The code on the class screen: you are checked in'
    ],
    symbol: '√',
  ),
  _Page(
    Icons.assignment_turned_in_rounded,
    'Hand in, get it back marked',
    'Send homework and exams as photos or a PDF from your phone.',
    points: ['Your marked paper with comments', 'Your marks from exam to exam'],
    symbol: 'Σ',
  ),
  _Page(
    Icons.notifications_active_rounded,
    'Never miss a thing',
    'You are told about new lessons, homework, marks and announcements.',
    points: ['Light or dark: you choose in Profile'],
    symbol: '∞',
  ),
];

const _parent = [
  _Page(
    Icons.family_restroom_rounded,
    'Your child at a glance',
    'Their courses, their latest mark and what is due, on one page.',
  ),
  _Page(
    Icons.fact_check_rounded,
    'Exams and homework',
    'Every mark and teacher\'s note as soon as it is published, and what was handed in.',
  ),
  _Page(
    Icons.event_available_rounded,
    'Attendance',
    'Present, late or absent for every lesson. You can tell us about an absence.',
  ),
  _Page(
    Icons.notifications_active_rounded,
    'Reports and news',
    'Progress reports to download, and a notification when there is news.',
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
  bool get _last => _page == _pages.length - 1;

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
    if (_last) {
      _finish();
    } else {
      _pager.nextPage(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// How far page [i] is from the middle of the screen: 0 in view, -1/1 a
  /// page away.
  double _offset(int i) {
    final p = _pager.hasClients && _pager.position.haveDimensions
        ? (_pager.page ?? 0)
        : _page.toDouble();
    return (i - p).clamp(-1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) =>
      widget.parent ? _parentTour(context) : _studentTour(context);

  // -- Students: calm and dark ----------------------------------------------

  Widget _studentTour(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Scaffold(
      backgroundColor: const Color(0xFF081A31),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F2C52), Color(0xFF081A31)],
              ),
            ),
          ),
          const CustomPaint(painter: _Grid()),
          // One big symbol per page, sliding slower than the page.
          AnimatedBuilder(
            animation: _pager,
            builder: (_, __) => Stack(
              children: [
                for (var i = 0; i < _pages.length; i++)
                  if (_offset(i).abs() < 1)
                    Positioned(
                      right: -40 + _offset(i) * -120,
                      top: 70,
                      child: Opacity(
                        opacity: 1 - _offset(i).abs(),
                        child: _Drift(
                          still: still,
                          child: Text(
                            _pages[i].symbol,
                            style: const TextStyle(
                              fontFamily: 'GoogleSans',
                              fontSize: 320,
                              height: 1,
                              color: Color(0x12FFFFFF),
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          // A soft blue light, high on the left.
          const Positioned(
            left: -120,
            top: -80,
            width: 420,
            height: 420,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Color(0x552B8CFF), Color(0x002B8CFF)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: Row(
                        children: [
                          for (var i = 0; i < _pages.length; i++)
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                height: 3,
                                decoration: BoxDecoration(
                                  color: i <= _page
                                      ? Colors.white
                                      : Colors.white24,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 14, 12, 0),
                      child: Row(
                        children: [
                          const _LogoTile(size: 30),
                          const Spacer(),
                          if (!_last)
                            TextButton(
                              onPressed: _finish,
                              style: TextButton.styleFrom(
                                  foregroundColor: Colors.white70),
                              child: const Text('Skip'),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _pager,
                        itemCount: _pages.length,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (_, i) => AnimatedBuilder(
                          animation: _pager,
                          builder: (_, child) {
                            final o = _offset(i);
                            // The words lag a little behind the swipe.
                            return Opacity(
                              opacity: (1 - o.abs() * 1.4).clamp(0.0, 1.0),
                              child: Transform.translate(
                                  offset: Offset(o * 60, 0), child: child),
                            );
                          },
                          child: _StudentPage(
                              page: _pages[i], index: i, total: _pages.length),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: _navy,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(27)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _last ? 'Let\'s go' : 'Next',
                                style: text.titleSmall?.copyWith(
                                    color: _navy, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -- Parents: plain and simple --------------------------------------------

  Widget _parentTour(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
                  child: Row(
                    children: [
                      const _LogoTile(size: 30),
                      const Spacer(),
                      if (!_last)
                        TextButton(
                            onPressed: _finish, child: const Text('Skip')),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pager,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) {
                      final p = _pages[i];
                      return LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: ConstrainedBox(
                            constraints:
                                BoxConstraints(minHeight: box.maxHeight),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 132,
                                  height: 132,
                                  decoration: BoxDecoration(
                                    color: t.primary.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child:
                                      Icon(p.icon, size: 60, color: t.primary),
                                ),
                                const SizedBox(height: 32),
                                Text(
                                  p.title,
                                  textAlign: TextAlign.center,
                                  style: text.headlineSmall?.copyWith(
                                      color: t.text,
                                      fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  p.body,
                                  textAlign: TextAlign.center,
                                  style: text.bodyLarge?.copyWith(
                                      color: t.textSecondary, height: 1.45),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _page ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? t.primary : t.border,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _next,
                      child: Text(_last ? 'Get started' : 'Next'),
                    ),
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

/// A student page: the feature's icon on a blue tile, its number, the
/// words, and two short points. Left-aligned, low on the screen.
class _StudentPage extends StatelessWidget {
  const _StudentPage(
      {required this.page, required this.index, required this.total});

  final _Page page;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3D9BFF), _blue],
                  ),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x662B8CFF),
                        blurRadius: 28,
                        offset: Offset(0, 10)),
                  ],
                ),
                child: Icon(page.icon, size: 34, color: Colors.white),
              ),
              const SizedBox(height: 26),
              Text(
                '${(index + 1).toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}',
                style: text.labelMedium?.copyWith(
                    color: _sky,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                page.title,
                style: text.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 1.15),
              ),
              const SizedBox(height: 12),
              Text(
                page.body,
                style: text.bodyLarge
                    ?.copyWith(color: Colors.white70, height: 1.45),
              ),
              const SizedBox(height: 18),
              for (final p in page.points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 8, right: 12),
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                            color: _sky, shape: BoxShape.circle),
                      ),
                      Expanded(
                        child: Text(p,
                            style:
                                text.bodyMedium?.copyWith(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

/// The logo, moving, on a small white tile.
class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(11),
        ),
        child: BrandIntro(size: size, colors: LogoColors.light),
      );
}

/// A slow sway and rise: barely there, never still.
class _Drift extends StatefulWidget {
  const _Drift({required this.child, required this.still});

  final Widget child;
  final bool still;

  @override
  State<_Drift> createState() => _DriftState();
}

class _DriftState extends State<_Drift> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void initState() {
    super.initState();
    if (!widget.still) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final a = _c.value * 2 * math.pi;
          return Transform.translate(
            offset: Offset(0, math.sin(a) * 10),
            child: Transform.rotate(angle: math.sin(a) * 0.05, child: child),
          );
        },
        child: widget.child,
      );
}

/// Faint graph paper.
class _Grid extends CustomPainter {
  const _Grid();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x0AFFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}
