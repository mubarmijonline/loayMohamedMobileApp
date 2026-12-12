import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Loay mark, drawn from its parts so it can move.
///
/// The logo is a face made of maths: a plus and a minus for eyes and an arc
/// for the smile, with LOAY under it. Geometry is measured off the bundled
/// `loay-logo-256.webp` (a 256 square), so the drawn mark matches the image.
///
/// * [BrandLoader]: the app's waiting sign in place of a spinning circle.
///   The smile draws itself and wipes away, the plus turns a quarter, the
///   minus blinks.
/// * [BrandIntro]: the first screen. From the finished logo (the launch
///   image) the plus pops and turns and the minus winks, then the mark keeps
///   breathing while the app loads.
class LogoColors {
  const LogoColors({
    required this.plus,
    required this.minus,
    required this.text,
  });

  final Color plus;
  final Color minus;
  final Color text;

  /// The logo's own colours (light) and the website's dark-mode logo.
  static const light = LogoColors(
    plus: Color(0xFF143864),
    minus: Color(0xFF1074D2),
    text: Color(0xFF1C3458),
  );
  static const dark = LogoColors(
    plus: Color(0xFF98B8E0),
    minus: Color(0xFFB8D8F4),
    text: Color(0xFF98B8E0),
  );

  /// One colour throughout, for a mark on a photo, a video or a button.
  factory LogoColors.mono(Color c) => LogoColors(plus: c, minus: c, text: c);

  static LogoColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Where each part is in a frame. Values run 0..1 unless said otherwise.
class LogoFrame {
  const LogoFrame({
    this.plusScale = 1,
    this.plusTurn = 0,
    this.minusScaleX = 1,
    this.minusScaleY = 1,
    this.smileFrom = 0,
    this.smileTo = 1,
    this.text = 0,
  });

  final double plusScale;

  /// Turns of the plus (0.25 is a quarter turn, which looks the same).
  final double plusTurn;
  final double minusScaleX;
  final double minusScaleY;

  /// The drawn stretch of the smile, left end 0 to right end 1.
  final double smileFrom;
  final double smileTo;

  /// LOAY written out, 0 none to 1 all; 0 leaves no room for it.
  final double text;
}

class LogoPainter extends CustomPainter {
  LogoPainter(this.frame, this.colors, {this.withText = false});

  final LogoFrame frame;
  final LogoColors colors;

  /// Room for LOAY under the face (the full 256 square); without it the face
  /// alone is fitted (its own box, y 27..179).
  final bool withText;

  // The face's box inside the 256 square.
  static const _faceTop = 22.0;
  static const _faceBottom = 184.0;
  static const _faceLeft = 36.0;
  static const _faceRight = 212.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (withText) {
      final s = math.min(size.width, size.height) / 256;
      canvas.translate((size.width - 256 * s) / 2, (size.height - 256 * s) / 2);
      canvas.scale(s);
    } else {
      const w = _faceRight - _faceLeft;
      const h = _faceBottom - _faceTop;
      final s = math.min(size.width / w, size.height / h);
      canvas.translate((size.width - w * s) / 2, (size.height - h * s) / 2);
      canvas.scale(s);
      canvas.translate(-_faceLeft, -_faceTop);
    }
    _plus(canvas);
    _minus(canvas);
    _smile(canvas);
    if (withText && frame.text > 0) _text(canvas);
    canvas.restore();
  }

  void _plus(Canvas canvas) {
    if (frame.plusScale <= 0) return;
    canvas.save();
    canvas.translate(71, 60);
    canvas.rotate(frame.plusTurn * 2 * math.pi);
    canvas.scale(frame.plusScale);
    // Arms 26 thick, 64 across and 66 tall, the inner corners filleted as
    // in the logo.
    const h = 13.0, w = 32.0, v = 33.0, r = 6.0;
    const fillet = Radius.circular(r);
    final path = Path()
      ..moveTo(-h, -v)
      ..lineTo(h, -v)
      ..lineTo(h, -h - r)
      ..arcToPoint(const Offset(h + r, -h), radius: fillet, clockwise: false)
      ..lineTo(w, -h)
      ..lineTo(w, h)
      ..lineTo(h + r, h)
      ..arcToPoint(const Offset(h, h + r), radius: fillet, clockwise: false)
      ..lineTo(h, v)
      ..lineTo(-h, v)
      ..lineTo(-h, h + r)
      ..arcToPoint(const Offset(-h - r, h), radius: fillet, clockwise: false)
      ..lineTo(-w, h)
      ..lineTo(-w, -h)
      ..lineTo(-h - r, -h)
      ..arcToPoint(const Offset(-h, -h - r), radius: fillet, clockwise: false)
      ..close();
    canvas.drawPath(path, Paint()..color = colors.plus);
    canvas.restore();
  }

  void _minus(Canvas canvas) {
    if (frame.minusScaleX <= 0 || frame.minusScaleY <= 0) return;
    canvas.save();
    canvas.translate(176, 64.5);
    canvas.scale(frame.minusScaleX, frame.minusScaleY);
    canvas.drawRRect(
      RRect.fromLTRBR(-32.5, -14, 32.5, 14, const Radius.circular(2)),
      Paint()..color = colors.minus,
    );
    canvas.restore();
  }

  void _smile(Canvas canvas) {
    final from = frame.smileFrom.clamp(0.0, 1.0);
    final to = frame.smileTo.clamp(0.0, 1.0);
    if (to - from <= 0.001) return;
    // A ring under the eyes, outer radius 67.5 and 27 thick, its flat ends
    // a little below the centre line (the logo's ends sit at y 114).
    const centre = Offset(125.2, 112.5);
    final rect = Rect.fromCircle(center: centre, radius: 54);
    const trim = 0.03;
    const span = math.pi - 2 * trim;
    // Left end round the bottom to the right end: angles fall from pi.
    canvas.drawArc(
      rect,
      math.pi - trim - from * span,
      -(to - from) * span,
      false,
      Paint()
        ..color = colors.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 27
        ..strokeCap = StrokeCap.butt,
    );
  }

  void _text(Canvas canvas) {
    // LOAY as thin strokes (the logo's A has no bar), written in order.
    canvas.save();
    canvas.translate(1, 0);
    final strokes = <List<Offset>>[
      const [Offset(75.5, 205), Offset(75.5, 229.5), Offset(97, 229.5)],
      [
        for (var i = 0; i <= 32; i++)
          Offset(
            114 + 12.2 * math.sin(i / 32 * 2 * math.pi),
            217.5 - 12.2 * math.cos(i / 32 * 2 * math.pi),
          ),
      ],
      const [Offset(130.5, 230.5), Offset(143, 205.5), Offset(155.5, 230.5)],
      const [Offset(158, 205.5), Offset(169.5, 218), Offset(181, 205.5)],
      const [Offset(169.5, 218), Offset(169.5, 230.5)],
    ];
    final paint = Paint()
      ..color = colors.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.7
      ..strokeJoin = StrokeJoin.miter;
    final per = 1 / strokes.length;
    for (var i = 0; i < strokes.length; i++) {
      final t = ((frame.text - i * per) / per).clamp(0.0, 1.0);
      if (t <= 0) break;
      final path = Path()..addPolygon(strokes[i], false);
      for (final metric in path.computeMetrics()) {
        canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LogoPainter old) =>
      old.frame != frame || old.colors != colors || old.withText != withText;
}

double _ease(double t) => Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));

/// The mark as a pull to refresh draws it, [p] 0 (nothing) to 1 (pulled far
/// enough: the whole face). The plus, then the minus, then the smile, so the
/// face builds under the finger; it hands over to [loaderFrame] at 0.55,
/// where the smile is also whole.
LogoFrame pullFrame(double p) {
  double span(double a, double b) => ((p - a) / (b - a)).clamp(0.0, 1.0);
  return LogoFrame(
    plusScale: Curves.easeOutBack.transform(span(0, 0.35)),
    minusScaleX: Curves.easeOutBack.transform(span(0.3, 0.6)),
    smileTo: _ease(span(0.55, 1)),
  );
}

/// One frame of the waiting loop, [t] running 0..1 each cycle.
LogoFrame loaderFrame(double t) {
  // Smile: drawn left to right in the first 55%, wiped left to right after.
  final draw = _ease(t / 0.55);
  final wipe = _ease((t - 0.55) / 0.45);
  // Plus: a quarter turn in the middle of the cycle.
  final turn = 0.25 * _ease((t - 0.2) / 0.45);
  // Minus: one blink near the end of the draw.
  final blinkT = ((t - 0.45) / 0.16).clamp(0.0, 1.0);
  final blink = 1 - 0.85 * math.sin(blinkT * math.pi);
  return LogoFrame(
    plusTurn: turn,
    minusScaleY: blink,
    smileFrom: wipe,
    smileTo: math.max(draw, 0.0001),
  );
}

/// The app's waiting sign: the Loay mark, moving.
class BrandLoader extends StatefulWidget {
  const BrandLoader({
    super.key,
    this.size = 44,
    this.color,
    this.colors,
    this.semanticLabel,
    this.from = 0,
  });

  final double size;

  /// Where in the loop to start (0.55: the whole face, as a finished pull
  /// leaves it).
  final double from;

  /// One colour for the whole mark (on video, photos or buttons); the
  /// logo's own colours when null.
  final Color? color;

  /// The logo's colours to use whatever the theme (on a white disc in dark
  /// mode, the light logo).
  final LogoColors? colors;
  final String? semanticLabel;

  @override
  State<BrandLoader> createState() => _BrandLoaderState();
}

class _BrandLoaderState extends State<BrandLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: widget.from,
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors ??
        (widget.color == null
            ? LogoColors.of(context)
            : LogoColors.mono(widget.color!));
    return Semantics(
      label: widget.semanticLabel ?? 'Loading',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(
              painter: LogoPainter(loaderFrame(_c.value), colors),
            ),
          ),
        ),
      ),
    );
  }
}

/// One frame of the opening, [t] 0..1. It starts from the finished logo,
/// as the iOS launch image shows it, so the handover does not jump: the plus
/// pops and turns a quarter, the minus winks twice, nothing disappears.
LogoFrame introFrame(double t) {
  double span(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
  double wink(double a, double b) => 1 - 0.85 * math.sin(span(a, b) * math.pi);
  final pop = math.sin(span(0.05, 0.5) * math.pi);
  return LogoFrame(
    plusScale: 1 + 0.18 * pop,
    plusTurn: 0.25 * Curves.easeInOutBack.transform(span(0.05, 0.55)),
    minusScaleY: math.min(wink(0.45, 0.62), wink(0.68, 0.85)),
    text: 1,
  );
}

/// The opening mark: says hello once, then waits with a slow breath (the
/// minus blinks now and then), LOAY staying written.
class BrandIntro extends StatefulWidget {
  const BrandIntro({super.key, this.size = 120, this.colors});

  final double size;
  final LogoColors? colors;

  @override
  State<BrandIntro> createState() => _BrandIntroState();
}

class _BrandIntroState extends State<BrandIntro> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..forward().whenComplete(_startIdle);

  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  void _startIdle() {
    if (mounted) _idle.repeat();
  }

  @override
  void dispose() {
    _intro.dispose();
    _idle.dispose();
    super.dispose();
  }

  LogoFrame _frame() {
    if (!_intro.isCompleted) return introFrame(_intro.value);
    final t = _idle.value;
    // A wink of the minus and a small bounce of the plus each breath.
    final blinkT = ((t - 0.7) / 0.12).clamp(0.0, 1.0);
    final bounce = math.sin(((t - 0.1) / 0.3).clamp(0.0, 1.0) * math.pi);
    return LogoFrame(
      plusScale: 1 + 0.08 * bounce,
      minusScaleY: 1 - 0.85 * math.sin(blinkT * math.pi),
      text: 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors ?? LogoColors.of(context);
    return Semantics(
      label: 'Loay',
      image: true,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_intro, _idle]),
            builder: (_, __) => CustomPaint(
              painter: LogoPainter(_frame(), colors, withText: true),
            ),
          ),
        ),
      ),
    );
  }
}
