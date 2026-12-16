import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'bones.dart';
import 'tokens.dart';

/// The website's surfaces: the backdrop every page sits on, tinted glass
/// panels, and the brand hero. Values are the website's (`theme.ts`).

/// Glass is opaque when the reader asked the phone for more contrast: frosted
/// translucency is exactly what that setting is meant to remove. (Flutter does
/// not expose iOS "Reduce Transparency"; "Increase Contrast" is the nearest.)
bool solidGlass(BuildContext context) =>
    MediaQuery.maybeHighContrastOf(context) ?? false;

/// The page ground: colour, 26 px graph paper, the aurora, and the maths
/// drawing painted in the brand gradient. It stays put while content scrolls
/// over it, which is what stops it reading as wallpaper.
///
/// Every page gets one through [BackdropPageTransitionsBuilder], so screens
/// keep a transparent Scaffold and never paint over it.
class MathsBackdrop extends StatelessWidget {
  const MathsBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final plain = solidGlass(context);
    return ColoredBox(
      color: t.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!plain)
            RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _GraphPaper(t.grid, 26)),
                  for (final g in t.aurora)
                    DecoratedBox(decoration: BoxDecoration(gradient: g)),
                  LayoutBuilder(
                    builder: (context, c) => Opacity(
                      opacity: t.etchOpacity,
                      child: ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: t.etchPaint.createShader,
                        // A phone gets the portrait composition, not a crop of
                        // the wide one (website: max-width 900px).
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
              ),
            ),
          BackdropGroup(child: child),
        ],
      ),
    );
  }
}

class _GraphPaper extends CustomPainter {
  _GraphPaper(this.color, this.step);

  final Color color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 0.0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GraphPaper old) => old.color != color || old.step != step;
}

/// Wraps the platform's own page transition so each page brings its
/// backdrop with it: pages then slide over one another cleanly, which a single
/// shared backdrop under transparent pages cannot do.
class BackdropPageTransitionsBuilder extends PageTransitionsBuilder {
  const BackdropPageTransitionsBuilder(this.inner);

  final PageTransitionsBuilder inner;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      inner.buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        // A full-screen dialog route (the player) brings its own ground.
        route.opaque ? MathsBackdrop(child: child) : child,
      );
}

/// `blur(9px) saturate(160%)`, the website's glass filter.
ui.ImageFilter _glassFilter(double blur, double saturate) {
  // Standard luminance-preserving saturation matrix.
  final s = saturate;
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final m = <double>[
    r + (1 - r) * s, g - g * s, b - b * s, 0, 0, //
    r - r * s, g + (1 - g) * s, b - b * s, 0, 0, //
    r - r * s, g - g * s, b + (1 - b) * s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
  return ui.ImageFilter.compose(
    outer: ui.ColorFilter.matrix(m),
    inner: ui.ImageFilter.blur(sigmaX: blur / 2, sigmaY: blur / 2),
  );
}

/// A lit pane of tinted glass: tint over a blur of what is behind it, a
/// hairline, a sheen along the top edge, and the card shadow.
///
/// [solid] is the thicker glass for dense text (dialogs, menus, the bars
/// content scrolls under).
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 16,
    this.solid = false,
    this.onTap,
    this.shadow = true,
    this.tint,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool solid;
  final VoidCallback? onTap;
  final bool shadow;

  /// Overrides the glass colour, e.g. a tone's fill.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final plain = solidGlass(context);
    final br = BorderRadius.circular(radius);
    final fill = tint ?? (plain ? t.surface : (solid ? t.glassSolid : t.glass));
    Widget body = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: br,
        child: Padding(padding: padding, child: child),
      ),
    );
    body = Stack(
      children: [
        body,
        // The lit top edge.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 1,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    t.glassSheen.withValues(alpha: 0),
                    t.glassSheen,
                    t.glassSheen.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: br,
        border: Border.all(color: t.glassBorder),
      ),
      child: body,
    );
    final clipped = ClipRRect(
      borderRadius: br,
      child: plain || tint != null
          ? decorated
          : BackdropFilter.grouped(
              filter: _glassFilter(solid ? 16 : 9, 1.6),
              child: decorated,
            ),
    );
    if (!shadow) return clipped;
    return CustomPaint(
      painter: OuterShadowPainter(t.shadowCard, radius),
      child: clipped,
    );
  }
}

/// A shadow drawn only outside a rounded box, as CSS draws `box-shadow`.
/// A BoxShadow would also paint under the box, and through translucent glass
/// that reads as a grey band inside the card.
class OuterShadowPainter extends CustomPainter {
  const OuterShadowPainter(this.shadows, this.radius);

  final List<BoxShadow> shadows;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect((Offset.zero & size).inflate(200))
        ..addRRect(box),
    );
    for (final s in shadows) {
      canvas.drawRRect(
        box.shift(s.offset).inflate(s.spreadRadius),
        s.toPaint(),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OuterShadowPainter old) =>
      old.shadows != shadows || old.radius != radius;
}

/// The brand hero that heads each main page on the website: the navy-to-blue
/// wash, a 34 px grid and a highlight in the corner, the title and a line
/// under it, and Mr. Loay's photo standing at the right.
class BrandHero extends StatelessWidget {
  const BrandHero({
    super.key,
    required this.title,
    this.subtitle,
    this.stat,
    this.portrait = true,
    this.leading,
  });

  final String title;
  final String? subtitle;

  /// Above the title, inside the card (the sign-in page puts the logo and
  /// Mr. Loay's name here).
  final Widget? leading;

  /// The bold line under the subtitle: "6 lessons · 2 watched".
  final String? stat;
  final bool portrait;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: t.heroGradient,
          boxShadow: t.shadowCard,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.5,
                child: CustomPaint(
                  painter: _GraphPaper(
                    const Color.fromRGBO(255, 255, 255, 0.06),
                    34,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.76, -1.2),
                    radius: 0.9,
                    colors: [
                      Colors.white.withValues(alpha: 0.08),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            if (portrait)
              Positioned(
                right: 0,
                bottom: 0,
                top: 8,
                child: Image.asset(
                  'assets/images/loay-instructor-400.webp',
                  fit: BoxFit.fitHeight,
                  alignment: Alignment.bottomRight,
                  // The photo is decoration; the page says who the teacher is.
                  excludeFromSemantics: true,
                ),
              ),
            Padding(
              // With a leading row it heads a page that must fit one screen
              // (sign-in), so it sits tighter.
              padding: EdgeInsets.fromLTRB(
                24,
                leading != null ? 16 : 26,
                portrait ? 128 : 24,
                leading != null ? 18 : 26,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(height: 14),
                  ],
                  Text(
                    title,
                    // Two lines beside the photo on a phone, as on the website.
                    style: (MediaQuery.sizeOf(context).width < 430
                            ? text.headlineSmall
                            : text.headlineMedium)
                        ?.copyWith(
                      color: t.onHero,
                      fontWeight: FontWeight.w500,
                      height: 1.15,
                    ),
                  ),
                  if (subtitle != null) ...[
                    SizedBox(height: leading != null ? 4 : 10),
                    Text(
                      subtitle!,
                      style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
                    ),
                  ],
                  if (stat != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      stat!,
                      style: text.titleSmall?.copyWith(
                        color: t.onHero,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A status pill in a tone: "To do", "Overdue", "Graded", "6 months to go".
class ToneChip extends StatelessWidget {
  const ToneChip({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.outlined = true,
  });

  final String label;
  final Tone tone;
  final IconData? icon;

  /// The website's status chips are outlined on glass; filled ones sit
  /// inside cards ("1/3 watched").
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: outlined ? tone.bg.withValues(alpha: 0.55) : tone.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tone.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: tone.fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: tone.fg,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The score ring: a percentage drawn as an arc with the number inside.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.percent,
    this.size = 64,
    this.stroke = 6,
    this.color,
  });

  /// 0 to 100.
  final double percent;
  final double size;
  final double stroke;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = isBones(context) ? t.surface2 : color ?? t.primary;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: (percent / 100).clamp(0, 1).toDouble(),
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              backgroundColor: t.surface2,
              valueColor: AlwaysStoppedAnimation(c),
            ),
          ),
          Text(
            '${percent.round()}%',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: size * 0.26,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// A round icon badge in a tone, as on the website's stat tiles.
class ToneIcon extends StatelessWidget {
  const ToneIcon({
    super.key,
    required this.icon,
    required this.tone,
    this.size = 32,
  });

  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bones = isBones(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bones ? context.tokens.surface2 : tone.bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: bones ? null : Icon(icon, size: size * 0.56, color: tone.fg),
    );
  }
}

/// The Loay mark, as the website shows it: the navy mark in light mode, its
/// own light-on-dark version in dark mode (`loay-logo-128-dark.webp`, the
/// website's file), so it never needs a white tile behind it.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.height = 38});

  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
        context.tokens.isDark
            ? 'assets/images/loay-logo-128-dark.webp'
            : 'assets/images/loay-logo-128.webp',
        height: height,
        semanticLabel: 'Loay',
      );
}
