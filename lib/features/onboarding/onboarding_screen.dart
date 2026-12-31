import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/assets.dart';
import '../../core/design/brand_loader.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/l10n/language.dart';
import '../../core/providers.dart';
import '../notifications/notice_gate.dart';

/// A short tour of the main features, once, after the first sign-in on this
/// phone: one for students, one for parents (owner, 2026-12-11). Skippable;
/// remembered per kind of account, so a parent who later signs in as a
/// student still gets the student tour.
///
/// Each page shows a small working piece of the app on the website's blue
/// card (graph paper, Mr. Loay's photo on the first page) rather than an
/// icon: a video filling its bar, a book question being scanned, a paper
/// ticked and marked in red pen. Students get the moving pieces; parents a
/// plainer, gentler version (owner, 2026-12-12).
final onboardingSeenProvider = StateProvider.family<bool, String>(
  (ref, kind) => ref.read(kvCacheProvider).getBool(_key(kind)),
);

String _key(String kind) => 'onboarding_seen_v1_$kind';

const _navy = Color(0xFF143864);
const _blue = Color(0xFF1074D2);
const _ink = Color(0xFF1B2433);
const _muted = Color(0xFF6B7585);
const _rule = Color(0xFFE6EAF0);
const _redPen = Color(0xFFD93025);
const _green = Color(0xFF1E9E5A);
const _amber = Color(0xFFE59A12);

enum _Scene { welcome, video, scan, marked, alerts, child, attendance, reports }

class _Page {
  const _Page(this.scene, this.title, this.body, {this.titleAr, this.bodyAr});
  final _Scene scene;
  final String title;
  final String body;

  /// The parent tour's Arabic, in the polite Egyptian the website's
  /// messages to parents use.
  final String? titleAr;
  final String? bodyAr;
}

const _student = [
  _Page(
    _Scene.welcome,
    'Welcome to Mr. Loay\'s class',
    'Your lessons, homework and exams, all in one app.',
  ),
  _Page(
    _Scene.video,
    'Lessons that remember you',
    'Videos pick up where you stopped. Change the speed, or skip back 10 seconds.',
  ),
  _Page(
    _Scene.scan,
    'Scan a question, watch the solution',
    'Point the Library scanner at your classified book. In class, scan the screen to check in.',
  ),
  _Page(
    _Scene.marked,
    'Hand in, get it back marked',
    'Send homework as photos or a PDF. Your paper comes back marked, with comments.',
  ),
  _Page(
    _Scene.alerts,
    'Never miss a thing',
    'New lessons, marks and announcements, the moment they are out.',
  ),
];

const _parent = [
  _Page(
    _Scene.welcome,
    'Follow your child with Mr. Loay',
    'Marks, homework and attendance, as soon as they happen.',
    titleAr: 'أهلاً بحضرتك مع مستر لؤي',
    bodyAr: 'الدرجات والواجبات والحضور، أول بأول.',
  ),
  _Page(
    _Scene.child,
    'Your child at a glance',
    'Their courses, latest mark and what is due, on one page.',
    titleAr: 'مستوى أولادك قدام حضرتك',
    bodyAr: 'الكورسات، وآخر درجة، والمطلوب منهم، كله في صفحة واحدة.',
  ),
  _Page(
    _Scene.attendance,
    'Every lesson accounted for',
    'Present, late or absent. You can tell us about an absence.',
    titleAr: 'كل حصة متسجلة',
    bodyAr: 'حاضر أو متأخر أو غايب، وحضرتك تقدر تبلغنا بأي غياب.',
  ),
  _Page(
    _Scene.reports,
    'Reports and news',
    'Download progress reports, and get a notification when there is news.',
    titleAr: 'التقارير والأخبار',
    bodyAr: 'حمّل تقارير المستوى، وهيوصل لحضرتك إشعار أول ما يكون فيه جديد.',
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.parent,
    this.initialPage = 0,
    this.arabic,
  });

  final bool parent;

  /// The parent tour's language; by default the phone's (previews set it).
  final bool? arabic;

  /// Previews open on a given page.
  final int initialPage;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final _pager = PageController(initialPage: widget.initialPage);
  late int _page = widget.initialPage;

  /// Parents only: the parent side's language (the phone's until chosen),
  /// switchable at the top; the choice carries on into the app.
  bool get _ar =>
      widget.parent && (widget.arabic ?? ref.watch(parentArabicProvider));

  /// Swipes run the other way in Arabic; the depth effects follow.
  double get _dir => _ar ? -1 : 1;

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
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// How far page [i] is from the middle of the screen: 0 in view, -1/1 a
  /// page away.
  double _offset(int i) {
    final p = _pager.hasClients && _pager.position.haveDimensions
        ? (_pager.page ?? _page.toDouble())
        : _page.toDouble();
    return (i - p).clamp(-1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Directionality(
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: MathsBackdrop(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                      child: Row(
                        children: [
                          const BrandIntro(size: 30),
                          const SizedBox(width: 10),
                          Text(
                            _ar ? 'لؤي مطاوع' : 'Loay Motawie',
                            style: text.titleSmall?.copyWith(
                              color: t.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          if (widget.parent)
                            TextButton.icon(
                              onPressed: () => setParentArabic(ref, !_ar),
                              icon:
                                  const Icon(Icons.translate_rounded, size: 18),
                              label: Text(_ar ? 'English' : 'عربي'),
                            ),
                          AnimatedOpacity(
                            opacity: _last ? 0 : 1,
                            duration: const Duration(milliseconds: 200),
                            child: TextButton(
                              onPressed: _last ? null : _finish,
                              child: Text(_ar ? 'تخطي' : 'Skip'),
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
                        itemBuilder: (_, i) => _pageAt(context, i),
                      ),
                    ),
                    _controls(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageAt(BuildContext context, int i) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final page = _pages[i];
    return LayoutBuilder(
      builder: (context, box) {
        // The card takes what the words leave.
        final stage = (box.maxHeight - 170).clamp(190.0, 420.0);
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: AnimatedBuilder(
            animation: _pager,
            builder: (_, __) {
              final o = _offset(i);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: stage,
                    width: double.infinity,
                    child: _Stage(
                      // The piece inside drifts against the swipe: depth.
                      shift: o * 40 * _dir,
                      child: _scene(page.scene, active: i == _page),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // The words follow a little behind the card.
                  Transform.translate(
                    offset: Offset(o * 70 * _dir, 0),
                    child: Opacity(
                      opacity: (1 - o.abs() * 1.6).clamp(0.0, 1.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _ar ? page.titleAr ?? page.title : page.title,
                            style: text.headlineSmall?.copyWith(
                              color: t.text,
                              fontWeight:
                                  _ar ? FontWeight.w700 : FontWeight.w500,
                              height: _ar ? 1.4 : 1.2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _ar ? page.bodyAr ?? page.body : page.body,
                            style: text.bodyLarge?.copyWith(
                              color: t.textSecondary,
                              height: _ar ? 1.6 : 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _scene(_Scene s, {required bool active}) => switch (s) {
        _Scene.welcome =>
          _Welcome(active: active, parent: widget.parent, ar: _ar),
        _Scene.video => _VideoScene(active: active),
        _Scene.scan => _ScanScene(active: active),
        _Scene.marked => _MarkedScene(active: active),
        _Scene.alerts => _AlertsScene(active: active),
        _Scene.child => _ChildScene(active: active, ar: _ar),
        _Scene.attendance => _AttendanceScene(active: active, ar: _ar),
        _Scene.reports => _ReportsScene(active: active, ar: _ar),
      };

  /// Dots on the left, the button on the right; on the last page the
  /// button opens out to the full width.
  Widget _controls(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              child: _last
                  ? const SizedBox.shrink()
                  : Row(
                      children: [
                        for (var i = 0; i < _pages.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.only(right: 6),
                            width: i == _page ? 22 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? t.primary
                                  : t.textSecondary.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                      ],
                    ),
            ),
            const Spacer(),
            AnimatedContainer(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              width: _last ? box.maxWidth : 132,
              height: 52,
              child: FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const StadiumBorder(),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    _last
                        ? (widget.parent
                            ? (_ar ? 'يلا نبدأ' : 'Get started')
                            : 'Start learning')
                        : (_ar ? 'التالي' : 'Next'),
                    key: ValueKey(_last),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -- The blue card ------------------------------------------------------------

/// The website's hero card: navy to blue, graph paper, a soft light top
/// right. [child] is drawn on a 300 x 260 canvas, scaled to fit.
class _Stage extends StatelessWidget {
  const _Stage({required this.child, this.shift = 0});

  final Widget child;
  final double shift;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: t.heroGradient),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _Grid()),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.8, -1.1),
                  radius: 0.95,
                  colors: [Color(0x22FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Transform.translate(
                offset: Offset(shift, 0),
                child: FittedBox(
                  child: SizedBox(width: 300, height: 260, child: child),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grid extends CustomPainter {
  const _Grid();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x12FFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 26) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 26) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}

// -- Timing -------------------------------------------------------------------

/// Plays [builder] from 0 to 1 each time its page comes into view; shown
/// finished when the phone asks for less motion.
class _Play extends StatefulWidget {
  const _Play({
    required this.active,
    required this.builder,
    this.ms = 1800,
  });

  final bool active;
  final int ms;
  final Widget Function(BuildContext context, double v) builder;

  @override
  State<_Play> createState() => _PlayState();
}

class _PlayState extends State<_Play> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.ms),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward();
  }

  @override
  void didUpdateWidget(_Play old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.builder(context, 1);
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => widget.builder(context, _c.value),
    );
  }
}

/// The share of [v] between [a] and [b], eased.
double _seg(
  double v,
  double a,
  double b, [
  Curve curve = Curves.easeOutCubic,
]) =>
    curve.transform(((v - a) / (b - a)).clamp(0.0, 1.0));

/// Fades and lifts [child] in as [p] goes 0 to 1.
Widget _rise(double p, Widget child, {double by = 18}) => Opacity(
      opacity: p,
      child: Transform.translate(offset: Offset(0, (1 - p) * by), child: child),
    );

/// A white card, as on the app's pages.
Widget _card({required Widget child, EdgeInsets? padding, double? width}) =>
    Container(
      width: width,
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33061A33),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );

/// A grey line of "text".
Widget _bar(double w, {double h = 7, Color c = _rule}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(h),
      ),
    );

const _small = TextStyle(fontSize: 11, color: _muted, height: 1.2);
const _strong = TextStyle(
  fontSize: 14,
  color: _ink,
  fontWeight: FontWeight.w600,
  height: 1.2,
);

// -- Scenes -------------------------------------------------------------------

/// Mr. Loay, the plus and minus of his logo around him, his name on a card.
class _Welcome extends StatelessWidget {
  const _Welcome({
    required this.active,
    required this.parent,
    this.ar = false,
  });

  final bool active;
  final bool parent;
  final bool ar;

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 1600,
        builder: (context, v) {
          final photo = _seg(v, 0, 0.55);
          final plus = _seg(v, 0.3, 0.75, Curves.elasticOut);
          final minus = _seg(v, 0.42, 0.87, Curves.elasticOut);
          final name = _seg(v, 0.55, 1);
          // Mirrored in Arabic: the photo on the left, the name on the right.
          final dir = ar ? -1.0 : 1.0;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                end: 10,
                bottom: -14,
                height: 270,
                child: _rise(
                  photo,
                  Image.asset(
                    AppAssets.heroPortraitSmall,
                    fit: BoxFit.fitHeight,
                    excludeFromSemantics: true,
                  ),
                  by: 40,
                ),
              ),
              PositionedDirectional(
                start: 34,
                top: 26,
                child: Transform.scale(
                  scale: plus,
                  child: const _Mark(plus: true),
                ),
              ),
              PositionedDirectional(
                start: 98,
                top: 70,
                child: Transform.scale(
                  scale: minus,
                  child: const _Mark(plus: false),
                ),
              ),
              PositionedDirectional(
                start: 0,
                bottom: 18,
                child: Opacity(
                  opacity: name,
                  child: Transform.translate(
                    offset: Offset((1 - name) * -30 * dir, 0),
                    child: _card(
                      padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ar ? 'مستر لؤي مطاوع' : 'Mr. Loay Motawie',
                            style: _strong,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ar
                                ? 'مدرس الرياضيات'
                                : parent
                                    ? 'Your child\'s maths teacher'
                                    : 'IGCSE and CNISE Maths',
                            style: _small,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

/// The plus and minus from the logo, as white tiles.
class _Mark extends StatelessWidget {
  const _Mark({required this.plus});

  final bool plus;

  @override
  Widget build(BuildContext context) => Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
        ),
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _bar(22, h: 5, c: Colors.white),
            if (plus)
              Container(
                width: 5,
                height: 22,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
          ],
        ),
      );
}

/// A lesson video: the bar fills to where you stopped, the speed pops in.
class _VideoScene extends StatelessWidget {
  const _VideoScene({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        builder: (context, v) {
          final card = _seg(v, 0, 0.35);
          final play = _seg(v, 0.2, 0.55, Curves.easeOutBack);
          final fill = _seg(v, 0.35, 0.85, Curves.easeInOutCubic) * 0.64;
          final chips = _seg(v, 0.7, 1, Curves.easeOutBack);
          final secs = (1190 * fill).round();
          final time =
              '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
          return Center(
            child: _rise(
              card,
              _card(
                width: 262,
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 136,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF0B2749), _navy],
                        ),
                      ),
                      child: Stack(
                        children: [
                          const Positioned(
                            left: 12,
                            top: 10,
                            child: Text(
                              'y = mx + c',
                              style: TextStyle(
                                color: Color(0x55FFFFFF),
                                fontSize: 18,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          Center(
                            child: Transform.scale(
                              scale: play,
                              child: Container(
                                width: 46,
                                height: 46,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: _navy,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            right: 10,
                            bottom: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$time / 19:50',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Stack(
                                  children: [
                                    _bar(242, h: 4, c: const Color(0x44FFFFFF)),
                                    _bar(
                                      242 * fill,
                                      h: 4,
                                      c: const Color(0xFF5AB0FF),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child:
                          Text('Straight-line graphs, part 2', style: _strong),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                      child: Row(
                        children: [
                          for (final c in ['1.5x', '-10s', '+10s'])
                            Transform.scale(
                              scale: chips,
                              child: Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F1FC),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  c,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: _blue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

/// A classified-book question; the frame finds its QR, a line sweeps it,
/// and the solution video comes up.
class _ScanScene extends StatelessWidget {
  const _ScanScene({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 2000,
        builder: (context, v) {
          final paper = _seg(v, 0, 0.3);
          final frame = _seg(v, 0.25, 0.45, Curves.easeOutBack);
          final sweep = _seg(v, 0.4, 0.75, Curves.easeInOut);
          final found = _seg(v, 0.75, 1, Curves.easeOutBack);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 6,
                child: _rise(
                  paper,
                  Transform.rotate(
                    angle: -0.03,
                    child: _card(
                      width: 236,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Row(
                            children: [
                              Text(
                                '7',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text('Classified, Algebra', style: _small),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _bar(140),
                                    const SizedBox(height: 7),
                                    _bar(120),
                                    const SizedBox(height: 7),
                                    _bar(132),
                                    const SizedBox(height: 7),
                                    _bar(80),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 58,
                                height: 58,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    const Positioned.fill(
                                      child: CustomPaint(painter: _Qr()),
                                    ),
                                    Positioned(
                                      left: -7,
                                      top: -7,
                                      right: -7,
                                      bottom: -7,
                                      child: Opacity(
                                        opacity: frame,
                                        child: Transform.scale(
                                          scale: 1.4 - 0.4 * frame,
                                          child: const CustomPaint(
                                            painter: _Corners(),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (sweep > 0 && sweep < 1)
                                      Positioned(
                                        left: -4,
                                        right: -4,
                                        top: sweep * 58 - 1,
                                        child: Container(
                                          height: 2,
                                          decoration: const BoxDecoration(
                                            color: _blue,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Color(0x991074D2),
                                                blurRadius: 8,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 14,
                child: Transform.scale(
                  scale: found,
                  child: _card(
                    padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _navy,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Solution video', style: _strong),
                            SizedBox(height: 2),
                            Text('Question 7, 4:12', style: _small),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

/// A small fixed QR-like pattern: three finder squares and a scatter.
class _Qr extends CustomPainter {
  const _Qr();

  static const _bits = [
    0x1D,
    0x0B,
    0x16,
    0x1A,
    0x0D,
    0x13,
    0x07,
    0x19,
    0x0E,
    0x15,
    0x1B,
    0x06,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 12;
    final p = Paint()..color = _navy;
    void finder(double x, double y) {
      canvas.drawRect(Rect.fromLTWH(x, y, cell * 4, cell * 4), p);
      canvas.drawRect(
        Rect.fromLTWH(x + cell * .8, y + cell * .8, cell * 2.4, cell * 2.4),
        Paint()..color = Colors.white,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + cell * 1.4, y + cell * 1.4, cell * 1.2, cell * 1.2),
        p,
      );
    }

    finder(0, 0);
    finder(cell * 8, 0);
    finder(0, cell * 8);
    for (var r = 0; r < 12; r++) {
      for (var c = 0; c < 12; c++) {
        final inFinder =
            (r < 5 && c < 5) || (r < 5 && c > 6) || (r > 6 && c < 5);
        if (inFinder) continue;
        if ((_bits[r] >> (c % 5)) & 1 == 1 && (r + c) % 3 != 0) {
          canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Qr old) => false;
}

/// The scanner's four corner brackets.
class _Corners extends CustomPainter {
  const _Corners();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _blue
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 12.0;
    final w = size.width, h = size.height;
    for (final c in [
      [Offset.zero, const Offset(l, 0), const Offset(0, l)],
      [Offset(w, 0), Offset(w - l, 0), const Offset(0, l)],
      [Offset(0, h), Offset(l, h), const Offset(0, -l)],
      [Offset(w, h), Offset(w - l, h), const Offset(0, -l)],
    ]) {
      final o = c[0];
      canvas.drawLine(o, c[1], p);
      canvas.drawLine(o, o + c[2], p);
    }
  }

  @override
  bool shouldRepaint(_Corners old) => false;
}

/// A handed-in paper: red ticks drawn one by one, then the mark circled in
/// red pen, the way Mr. Loay marks.
class _MarkedScene extends StatelessWidget {
  const _MarkedScene({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 2000,
        builder: (context, v) {
          final paper = _seg(v, 0, 0.25);
          final ticks = [
            _seg(v, 0.25, 0.4),
            _seg(v, 0.38, 0.53),
            _seg(v, 0.51, 0.66),
          ];
          final ring = _seg(v, 0.66, 0.9, Curves.easeInOut);
          final mark = _seg(v, 0.7, 0.95, Curves.easeOutBack);
          return Center(
            child: _rise(
              paper,
              Transform.rotate(
                angle: 0.025,
                child: _card(
                  width: 232,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Homework 6', style: _strong),
                                SizedBox(height: 3),
                                Text('Simultaneous equations', style: _small),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 62,
                            height: 40,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(painter: _Ring(ring)),
                                ),
                                Transform.scale(
                                  scale: mark,
                                  child: const Text(
                                    '7/8',
                                    style: TextStyle(
                                      color: _redPen,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Text('${i + 1}.', style: _small),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _bar(
                                      [130.0, 110.0, 140.0][i],
                                      c: const Color(0xFFC9D3E3),
                                    ),
                                    const SizedBox(height: 5),
                                    _bar(
                                      [90.0, 120.0, 70.0][i],
                                      c: const Color(0xFFC9D3E3),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 26,
                                height: 22,
                                child: CustomPaint(painter: _Tick(ticks[i])),
                              ),
                            ],
                          ),
                        ),
                      Opacity(
                        opacity: mark.clamp(0.0, 1.0),
                        child: const Text(
                          'Neat working. Check the sign in 3b.',
                          style: TextStyle(
                            color: _redPen,
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// A red pen tick, drawn as far as [p].
class _Tick extends CustomPainter {
  const _Tick(this.p);

  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.1, size.height * 0.55)
      ..quadraticBezierTo(
        size.width * 0.3,
        size.height * 0.7,
        size.width * 0.38,
        size.height * 0.92,
      )
      ..quadraticBezierTo(
        size.width * 0.6,
        size.height * 0.35,
        size.width * 0.95,
        size.height * 0.05,
      );
    _drawPart(canvas, path, p);
  }

  @override
  bool shouldRepaint(_Tick old) => old.p != p;
}

/// A loose hand-drawn ring round the mark, drawn as far as [p].
class _Ring extends CustomPainter {
  const _Ring(this.p);

  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0) return;
    final c = size.center(Offset.zero);
    final path = Path();
    // A little over one turn, slightly wobbly, as a pen does.
    for (var i = 0; i <= 60; i++) {
      final a = -math.pi * 0.7 + i / 60 * math.pi * 2.15;
      final r = 1 + 0.06 * math.sin(i / 60 * math.pi * 3);
      final pt = c +
          Offset(
            math.cos(a) * size.width / 2 * r,
            math.sin(a) * size.height / 2 * r,
          );
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    _drawPart(canvas, path, p);
  }

  @override
  bool shouldRepaint(_Ring old) => old.p != p;
}

void _drawPart(Canvas canvas, Path path, double p) {
  final pen = Paint()
    ..color = _redPen
    ..strokeWidth = 2.6
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  for (final m in path.computeMetrics()) {
    canvas.drawPath(m.extractPath(0, m.length * p), pen);
  }
}

/// Three notifications dropping in, one after another.
class _AlertsScene extends StatelessWidget {
  const _AlertsScene({required this.active});

  final bool active;

  static const _items = [
    (Icons.play_circle_rounded, 'New lesson', 'Vectors, part 1', _blue),
    (Icons.task_alt_rounded, 'Homework marked', 'Homework 6: 7/8', _green),
    (Icons.campaign_rounded, 'Mr. Loay', 'Exam 3 is on Sunday at 5', _amber),
  ];

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 1600,
        builder: (context, v) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _items.length; i++)
              Builder(
                builder: (_) {
                  final p =
                      _seg(v, i * 0.22, i * 0.22 + 0.45, Curves.easeOutBack);
                  final it = _items[i];
                  return Opacity(
                    opacity: p.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, (1 - p) * -24),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _card(
                          width: 268,
                          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: it.$4.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(it.$1, color: it.$4, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(it.$2, style: _strong),
                                    const SizedBox(height: 2),
                                    Text(it.$3, style: _small),
                                  ],
                                ),
                              ),
                              Text(
                                i == 0 ? 'now' : '${i * 12}m',
                                style: _small,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      );
}

// -- Parent scenes: plain, a gentle rise --------------------------------------

class _ChildScene extends StatelessWidget {
  const _ChildScene({required this.active, this.ar = false});

  final bool active;
  final bool ar;

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 700,
        builder: (context, v) => Center(
          child: _rise(
            _seg(v, 0, 1),
            _card(
              width: 260,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE8F1FC),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          ar ? 'س' : 'SA',
                          style: const TextStyle(
                            color: _blue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ar ? 'سلمى' : 'Salma', style: _strong),
                          const SizedBox(height: 2),
                          Text(
                            ar
                                ? 'رياضيات IGCSE، سنة 10'
                                : 'IGCSE Maths, Year 10',
                            style: _small,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: _rule),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ar ? 'آخر امتحان' : 'Latest exam',
                          style: _small,
                        ),
                      ),
                      const Text('34/40', style: _strong),
                      const SizedBox(width: 8),
                      const _Pill('A', _green),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ar ? 'الواجب الجاي' : 'Next homework',
                          style: _small,
                        ),
                      ),
                      Text(ar ? 'الخميس' : 'Thursday', style: _strong),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _AttendanceScene extends StatelessWidget {
  const _AttendanceScene({required this.active, this.ar = false});

  final bool active;
  final bool ar;

  static const _week = [
    ('Sat', 'سبت', _green, Icons.check_rounded),
    ('Sun', 'حد', _green, Icons.check_rounded),
    ('Mon', 'اتنين', _amber, Icons.schedule_rounded),
    ('Tue', 'تلات', _green, Icons.check_rounded),
    ('Wed', 'أربع', _redPen, Icons.close_rounded),
  ];

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 900,
        builder: (context, v) => Center(
          child: _rise(
            _seg(v, 0, 0.7),
            _card(
              width: 262,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ar ? 'الأسبوع ده' : 'This week', style: _strong),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < _week.length; i++)
                        Opacity(
                          opacity: _seg(v, 0.3 + i * 0.1, 0.6 + i * 0.1),
                          child: Column(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: _week[i].$3.withValues(alpha: 0.13),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _week[i].$4,
                                  size: 18,
                                  color: _week[i].$3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                ar ? _week[i].$2 : _week[i].$1,
                                style: _small,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Pill(ar ? '3 حضور' : '3 present', _green),
                      const SizedBox(width: 6),
                      _Pill(ar ? '1 تأخير' : '1 late', _amber),
                      const SizedBox(width: 6),
                      _Pill(ar ? '1 غياب' : '1 absent', _redPen),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _ReportsScene extends StatelessWidget {
  const _ReportsScene({required this.active, this.ar = false});

  final bool active;
  final bool ar;

  @override
  Widget build(BuildContext context) => _Play(
        active: active,
        ms: 900,
        builder: (context, v) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _rise(
              _seg(v, 0, 0.7),
              _card(
                width: 262,
                padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _redPen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: _redPen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ar ? 'تقرير المستوى' : 'Progress report',
                            style: _strong,
                          ),
                          const SizedBox(height: 2),
                          Text(ar ? 'الترم الأول' : 'Term 1', style: _small),
                        ],
                      ),
                    ),
                    const Icon(Icons.download_rounded, color: _blue, size: 22),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            _rise(
              _seg(v, 0.3, 1),
              _card(
                width: 262,
                padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _blue.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.notifications_rounded,
                        color: _blue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ar ? 'اتصحح امتحان 3' : 'Exam 3 marked',
                            style: _strong,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ar ? 'سلمى جابت 34/40' : 'Salma scored 34/40',
                            style: _small,
                          ),
                        ],
                      ),
                    ),
                    Text(ar ? 'دلوقتي' : 'now', style: _small),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

/// [child] (a home), after the tour the first time. Every way into a home
/// goes through this: the root, the '/home' route a student's sign-in
/// opens, and the end of completing a profile. Before, only the root
/// checked, so a student who signed in saw the tour only on the next launch.
class TourThen extends ConsumerWidget {
  const TourThen({super.key, required this.parent, required this.child});

  final bool parent;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(onboardingSeenProvider(parent ? 'parent' : 'student'))
          ? NoticeGate(parent: parent, child: child)
          : OnboardingScreen(parent: parent);
}
