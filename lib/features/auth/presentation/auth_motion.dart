import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/design/brand_loader.dart';
import '../../../core/design/tokens.dart';

/// Motion for the sign-in screens: the brand wash with maths drifting
/// through it, a button that becomes the Loay mark while it works, a shake
/// for a wrong answer, six code boxes and a countdown ring. Everything holds
/// still when the phone asks for less motion.
bool _still(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// The brand wash behind the sign-in screens, with + − × ÷ π √ Σ drifting
/// slowly upward, as the website's maths backdrop but alive.
class AuthBackdrop extends StatefulWidget {
  const AuthBackdrop({super.key, required this.child, this.etched = false});

  final Widget child;

  /// The website's etched maths drawing (maths-bg-portrait.svg) in white
  /// over the wash, with graph paper: Loay's own backdrop.
  final bool etched;

  @override
  State<AuthBackdrop> createState() => _AuthBackdropState();
}

class _AuthBackdropState extends State<AuthBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 28),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: t.heroGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.etched) ...[
            const CustomPaint(painter: _Grid()),
            LayoutBuilder(
              builder: (context, c) => Opacity(
                // Faint: a texture, not a second thing to read.
                opacity: 0.07,
                child: ColorFiltered(
                  colorFilter:
                      const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                  child: SvgPicture.asset(
                    c.maxWidth < 900
                        ? 'assets/images/maths-bg-portrait.svg'
                        : 'assets/images/maths-bg.svg',
                    fit: BoxFit.cover,
                    width: c.maxWidth,
                    height: c.maxHeight,
                  ),
                ),
              ),
            ),
          ],
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(
                painter: _Glyphs(
                  _c.value,
                  t.onHero.withValues(alpha: widget.etched ? 0.08 : 0.10),
                  count: widget.etched ? 8 : 14,
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _Glyphs extends CustomPainter {
  _Glyphs(this.t, this.color, {this.count = 14});

  final double t;
  final Color color;

  /// How many drift at once: few, so the screen stays calm.
  final int count;

  static const _marks = [
    '+',
    '−',
    '×',
    '÷',
    'π',
    '√x',
    'Σ',
    '∞',
    'x²',
    '∫',
    'θ',
    'Δ',
    'dy/dx',
    'a²+b²',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = 0.6 + rnd.nextDouble() * 0.8;
      final phase = rnd.nextDouble();
      final y = size.height * (1.1 - ((phase + t * speed) % 1.0) * 1.25);
      final fontSize = 18 + rnd.nextDouble() * 34;
      final sway = math.sin((t * speed + phase) * 2 * math.pi) * 14;
      final tp = TextPainter(
        text: TextSpan(
          text: _marks[i % _marks.length],
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            // The app's own font has every symbol (π √ Σ ∫ θ Δ ²).
            fontFamily: 'GoogleSans',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(x + sway, y);
      canvas.rotate((rnd.nextDouble() - 0.5) * 0.6 + t * speed);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Glyphs old) => old.t != t || old.color != color;
}

/// Faint graph paper, as behind the website's heroes.
class _Grid extends CustomPainter {
  const _Grid();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}

/// A full-width filled button that shrinks into a circle holding the moving
/// Loay mark while [busy], and grows back.
class MorphButton extends StatelessWidget {
  const MorphButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const height = 54.0;
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeInOutCubic,
          width: busy ? height : box.maxWidth,
          height: height,
          decoration: BoxDecoration(
            gradient: onPressed == null && !busy ? null : t.heroGradient,
            color: onPressed == null && !busy ? t.surface2 : null,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: busy || onPressed == null ? null : t.shadow2,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(height / 2),
              onTap: busy ? null : onPressed,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: busy
                    ? const Padding(
                        key: ValueKey('busy'),
                        padding: EdgeInsets.all(12),
                        child: BrandLoader(color: Colors.white),
                      )
                    : Row(
                        key: const ValueKey('label'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon,
                              size: 20,
                              color:
                                  onPressed == null ? t.textDisabled : t.onHero,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: onPressed == null
                                        ? t.textDisabled
                                        : t.onHero,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shakes its child sideways each time [trigger] changes (a wrong password
/// or code), with a light tap of the phone's haptics.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && widget.trigger > 0) {
      HapticFeedback.mediumImpact();
      if (!_still(context)) _c.forward(from: 0);
    }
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
          final dx = math.sin(_c.value * math.pi * 6) * 12 * (1 - _c.value);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: widget.child,
      );
}

/// Six boxes over one hidden field: the field keeps the keyboard, paste and
/// the phone's one-time-code autofill; the boxes show the digits, the box
/// that is next lit and pulsing. [state] colours them: wrong turns them red,
/// right green.
enum CodeState { typing, checking, wrong, right }

class CodeBoxes extends StatefulWidget {
  const CodeBoxes({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onComplete,
    this.state = CodeState.typing,
    this.length = 6,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onComplete;
  final CodeState state;
  final int length;

  @override
  State<CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<CodeBoxes>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    widget.focusNode.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    widget.focusNode.removeListener(_changed);
    _pulse.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    final text = widget.controller.text;
    if (text.length == widget.length && widget.state == CodeState.typing) {
      widget.onComplete(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = widget.controller.text;
    final focused = widget.focusNode.hasFocus;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: 'Verification code, ${text.length} of ${widget.length} digits',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Android's Back hides the keyboard but leaves the field focused, so
        // asking for focus again did nothing and the code could not be typed.
        // Already focused: show the keyboard; else focus (which shows it).
        onTap: () {
          if (widget.focusNode.hasFocus) {
            SystemChannels.textInput.invokeMethod<void>('TextInput.show');
          } else {
            widget.focusNode.requestFocus();
          }
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            // The real field: invisible, under the boxes and as big as
            // them, and what the keyboard, paste and autofill talk to.
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  key: const Key('code-field'),
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: widget.length,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    isCollapsed: true,
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.length; i++) ...[
                  if (i > 0) SizedBox(width: i == widget.length ~/ 2 ? 14 : 8),
                  _box(context, t, textTheme, i, text, focused),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(
    BuildContext context,
    AppTokens t,
    TextTheme textTheme,
    int i,
    String text,
    bool focused,
  ) {
    final filled = i < text.length;
    final current = focused && i == text.length && i < widget.length;
    final (Color border, Color fill) = switch (widget.state) {
      CodeState.wrong => (t.danger.line, t.danger.bg),
      CodeState.right => (t.success.line, t.success.bg),
      _ => (
          current || filled ? t.primary : t.border,
          filled ? t.surface : t.surface2,
        ),
    };
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, child) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        width: 46,
        height: 56,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: border,
            width: current ? 2 + _pulse.value : (filled ? 2 : 1.2),
          ),
          boxShadow: current
              ? [
                  BoxShadow(
                    color: t.primary.withValues(alpha: 0.18 * _pulse.value),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: child,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (c, a) => ScaleTransition(
          scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
          child: FadeTransition(opacity: a, child: c),
        ),
        child: widget.state == CodeState.checking && filled
            ? _Wave(key: ValueKey('w$i'), index: i, color: t.primary)
            : Text(
                filled ? text[i] : '',
                key: ValueKey('d$i${filled ? text[i] : ''}'),
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
      ),
    );
  }
}

/// A dot bobbing in each box, one after another, while the code is checked.
class _Wave extends StatefulWidget {
  const _Wave({super.key, required this.index, required this.color});
  final int index;
  final Color color;

  @override
  State<_Wave> createState() => _WaveState();
}

class _WaveState extends State<_Wave> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final p = (_c.value - widget.index * 0.1) % 1.0;
          final lift = math.sin(p * math.pi * 2).clamp(0.0, 1.0) * 8;
          return Transform.translate(
            offset: Offset(0, -lift),
            child: Container(
              width: 10,
              height: 10,
              decoration:
                  BoxDecoration(color: widget.color, shape: BoxShape.circle),
            ),
          );
        },
      );
}

/// Seconds left as a ring that empties, the number inside.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.left,
    required this.total,
    this.size = 34,
  });

  final int left;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final share = total <= 0 ? 0.0 : (left / total).clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: share),
            duration: const Duration(milliseconds: 900),
            builder: (_, v, __) => CircularProgressIndicator(
              value: v,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
              backgroundColor: t.surface2,
              valueColor: AlwaysStoppedAnimation(t.primary),
            ),
          ),
          Text(
            '$left',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
