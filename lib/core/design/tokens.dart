import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The website's colour tokens, one for one.
///
/// Source of truth: `loay_mohamed/frontend/student-portal/src/design-system/
/// tokens.ts`. Every value below is copied from there; when the website
/// changes a token, change it here too. Names follow the website's so a
/// screen can be compared with its web page token by token.
///
/// Reach for these through `context.tokens`, never a hex in a screen: a hex is
/// a light-mode value that survives into dark mode unchanged.
@immutable
class Tone {
  const Tone({required this.fg, required this.bg, required this.line});

  /// Text and icons in the tone.
  final Color fg;

  /// The fill behind them.
  final Color bg;

  /// The hairline around the fill.
  final Color line;
}

/// Both logo colours, straight off the artwork.
class Brand {
  Brand._();
  static const navy = Color(0xFF163963);
  static const blue = Color(0xFF1174D3);
}

@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.isDark,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.onPrimary,
    required this.brandInk,
    required this.text,
    required this.textSecondary,
    required this.textDisabled,
    required this.border,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.hover,
    required this.selected,
    required this.selectedText,
    required this.selectedHover,
    required this.onTone,
    required this.mediaWell,
    required this.grid,
    required this.aurora,
    required this.etchPaint,
    required this.etchOpacity,
    required this.glass,
    required this.glassSolid,
    required this.glassBorder,
    required this.glassSheen,
    required this.heroGradient,
    required this.onHero,
    required this.onHeroMuted,
    required this.onHeroLine,
    required this.shadow1,
    required this.shadow2,
    required this.shadowCard,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.neutral,
  });

  final bool isDark;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color onPrimary;

  /// The logo navy, adjusted per mode so it stays legible as text.
  final Color brandInk;
  final Color text;
  final Color textSecondary;
  final Color textDisabled;
  final Color border;

  /// The page behind everything.
  final Color bg;

  /// Cards, sheets, bars, when they cannot be glass.
  final Color surface;

  /// A step back from [surface]: wells, table heads, inset panels.
  final Color surface2;
  final Color hover;
  final Color selected;
  final Color selectedText;
  final Color selectedHover;

  /// Text on a filled tone (a solid "Late" pill). Flips with the mode.
  final Color onTone;

  /// Behind a video thumbnail or player: dark in both modes.
  final Color mediaWell;

  /// Graph-paper ruling behind the page. Deliberately near-invisible.
  final Color grid;

  /// Broad blooms of brand blue, cyan and violet under the maths, so the
  /// glass has something to blur.
  final List<RadialGradient> aurora;

  /// The maths drawing is painted with this through a mask.
  final LinearGradient etchPaint;
  final double etchOpacity;

  /// Tinted glass for cards and chrome.
  final Color glass;

  /// Thicker glass for dialogs, menus and the bars content scrolls under.
  final Color glassSolid;
  final Color glassBorder;

  /// The lit top edge of a glass panel.
  final Color glassSheen;

  /// The brand wash behind page heroes.
  final LinearGradient heroGradient;
  final Color onHero;
  final Color onHeroMuted;
  final Color onHeroLine;
  final List<BoxShadow> shadow1;
  final List<BoxShadow> shadow2;
  final List<BoxShadow> shadowCard;
  final Tone success;
  final Tone warning;
  final Tone danger;
  final Tone info;
  final Tone neutral;

  // CSS `linear-gradient(<deg>, ...)`: 0deg points up, angles run
  // clockwise, so the end is (sin, -cos) in Flutter's y-down alignment.
  static Alignment _to(double deg) {
    final r = deg * math.pi / 180;
    return Alignment(math.sin(r), -math.cos(r));
  }

  static LinearGradient _linear(
    double deg,
    List<Color> colors, [
    List<double>? stops,
  ]) =>
      LinearGradient(
        begin: -_to(deg),
        end: _to(deg),
        colors: colors,
        stops: stops,
      );

  // `radial-gradient(W% H% at X% Y%, colour, transparent 72%)`. The website's
  // blooms are ellipses; a circle sized to the larger axis reads the same at
  // phone and tablet aspect ratios.
  static RadialGradient _bloom(double x, double y, double r, Color c) =>
      RadialGradient(
        center: Alignment(x * 2 - 1, y * 2 - 1),
        radius: r,
        colors: [c, c.withValues(alpha: 0)],
        stops: const [0, 0.72],
      );

  static List<BoxShadow> _shadows(List<(double, double, Color)> s) => [
        for (final (y, blur, c) in s)
          BoxShadow(offset: Offset(0, y), blurRadius: blur, color: c),
      ];

  static final light = AppTokens(
    isDark: false,
    primary: const Color(0xFF0F67BC),
    primaryDark: const Color(0xFF0A4F9B),
    primaryLight: const Color(0xFF4F9AE4),
    onPrimary: const Color(0xFFFFFFFF),
    brandInk: Brand.navy,
    text: const Color(0xFF14243D),
    textSecondary: const Color(0xFF55677F),
    textDisabled: const Color(0xFF73859F),
    border: const Color(0xFFD9E2EE),
    bg: const Color(0xFFF2F6FB),
    surface: const Color(0xFFFFFFFF),
    surface2: const Color(0xFFEEF3FA),
    hover: const Color(0xFFE9F1FB),
    selected: const Color(0xFFDCEAFF),
    selectedText: const Color(0xFF0B57A4),
    selectedHover: const Color(0xFFCDE2FD),
    onTone: const Color(0xFFFFFFFF),
    mediaWell: const Color(0xFF0F1B2D),
    grid: const Color.fromRGBO(22, 57, 99, 0.05),
    aurora: [
      _bloom(0.04, 0.08, 0.7, const Color.fromRGBO(17, 116, 211, 0.26)),
      _bloom(0.96, 0.02, 0.62, const Color.fromRGBO(8, 145, 178, 0.20)),
      _bloom(0.82, 0.98, 0.72, const Color.fromRGBO(109, 90, 224, 0.22)),
      _bloom(0.18, 1.00, 0.64, const Color.fromRGBO(17, 116, 211, 0.18)),
    ],
    etchPaint: _linear(118, const [
      Color(0xFF163963),
      Color(0xFF1B6B7A),
      Color(0xFF4A3F8F),
    ], const [
      0,
      0.46,
      1,
    ]),
    etchOpacity: 0.20,
    glass: const Color.fromRGBO(255, 255, 255, 0.76),
    glassSolid: const Color.fromRGBO(255, 255, 255, 0.90),
    glassBorder: const Color.fromRGBO(22, 57, 99, 0.10),
    glassSheen: const Color.fromRGBO(255, 255, 255, 0.85),
    heroGradient: _linear(135, const [
      Color(0xFF163963),
      Color(0xFF12406F),
      Color(0xFF1174D3),
    ], const [
      0,
      0.48,
      1,
    ]),
    onHero: const Color(0xFFFFFFFF),
    onHeroMuted: const Color.fromRGBO(255, 255, 255, 0.74),
    onHeroLine: const Color.fromRGBO(255, 255, 255, 0.16),
    shadow1: _shadows([(1, 2, const Color.fromRGBO(22, 57, 99, 0.10))]),
    shadow2: _shadows([
      (1, 3, const Color.fromRGBO(22, 57, 99, 0.16)),
      (6, 16, const Color.fromRGBO(22, 57, 99, 0.10)),
    ]),
    shadowCard: _shadows([(10, 30, const Color.fromRGBO(22, 57, 99, 0.09))]),
    // A teal-leaning green beside the navy and blue (owner, 2026-10-25).
    success: const Tone(
      fg: Color(0xFF0E7C66),
      bg: Color(0xFFE0F4EF),
      line: Color(0xFFB3E2D6),
    ),
    warning: const Tone(
      fg: Color(0xFF8F5600),
      bg: Color(0xFFFDF2DC),
      line: Color(0xFFF0D59A),
    ),
    danger: const Tone(
      fg: Color(0xFFB3261E),
      bg: Color(0xFFFCE9E7),
      line: Color(0xFFF4BCB6),
    ),
    info: const Tone(
      fg: Color(0xFF0B57A4),
      bg: Color(0xFFE2EEFF),
      line: Color(0xFFBCD8FB),
    ),
    neutral: const Tone(
      fg: Color(0xFF55677F),
      bg: Color(0xFFEEF2F7),
      line: Color(0xFFDBE3EE),
    ),
  );

  /// Dark is navy, not grey: switching modes reads as a change of lighting.
  static final dark = AppTokens(
    isDark: true,
    primary: const Color(0xFF6CADF5),
    primaryDark: const Color(0xFF4A93E8),
    primaryLight: const Color(0xFFA8CEFF),
    onPrimary: const Color(0xFF06192E),
    brandInk: const Color(0xFFA8CEFF),
    text: const Color(0xFFE9F0FA),
    textSecondary: const Color(0xFF9FB2CB),
    textDisabled: const Color(0xFF798CA2),
    border: const Color(0xFF1E3454),
    bg: const Color(0xFF03080F),
    surface: const Color(0xFF081326),
    surface2: const Color(0xFF0D1C33),
    hover: const Color(0xFF12253F),
    selected: const Color(0xFF17365E),
    selectedText: const Color(0xFFCFE3FF),
    selectedHover: const Color(0xFF1E4472),
    onTone: const Color(0xFF03080F),
    mediaWell: const Color(0xFF01050A),
    grid: const Color.fromRGBO(140, 185, 245, 0.05),
    aurora: [
      _bloom(0.04, 0.08, 0.7, const Color.fromRGBO(14, 86, 196, 0.62)),
      _bloom(0.96, 0.02, 0.62, const Color.fromRGBO(9, 100, 140, 0.40)),
      _bloom(0.82, 0.98, 0.72, const Color.fromRGBO(88, 52, 196, 0.54)),
      _bloom(0.18, 1.00, 0.64, const Color.fromRGBO(14, 86, 196, 0.40)),
    ],
    etchPaint: _linear(118, const [
      Color(0xFF57A9F5),
      Color(0xFF4FD0E0),
      Color(0xFFA08CFF),
    ], const [
      0,
      0.46,
      1,
    ]),
    etchOpacity: 0.28,
    glass: const Color.fromRGBO(9, 21, 40, 0.58),
    glassSolid: const Color.fromRGBO(8, 19, 38, 0.84),
    glassBorder: const Color.fromRGBO(140, 185, 245, 0.15),
    glassSheen: const Color.fromRGBO(168, 206, 255, 0.20),
    heroGradient: _linear(135, const [
      Color(0xFF071A33),
      Color(0xFF0B2749),
      Color(0xFF12437C),
    ], const [
      0,
      0.48,
      1,
    ]),
    onHero: const Color(0xFFEAF2FD),
    onHeroMuted: const Color.fromRGBO(234, 242, 253, 0.70),
    onHeroLine: const Color.fromRGBO(234, 242, 253, 0.14),
    shadow1: _shadows([(1, 2, const Color.fromRGBO(0, 0, 0, 0.6))]),
    shadow2: _shadows([
      (2, 8, const Color.fromRGBO(0, 0, 0, 0.6)),
      (12, 28, const Color.fromRGBO(0, 0, 0, 0.5)),
    ]),
    shadowCard: _shadows([(18, 44, const Color.fromRGBO(0, 0, 0, 0.58))]),
    success: const Tone(
      fg: Color(0xFF6FD8BF),
      bg: Color(0xFF082420),
      line: Color(0xFF14403A),
    ),
    warning: const Tone(
      fg: Color(0xFFF6C46A),
      bg: Color(0xFF291E0A),
      line: Color(0xFF463414),
    ),
    danger: const Tone(
      fg: Color(0xFFFF9D94),
      bg: Color(0xFF2C1211),
      line: Color(0xFF4B1F1D),
    ),
    info: const Tone(
      fg: Color(0xFF9CC7FF),
      bg: Color(0xFF0B1E3A),
      line: Color(0xFF1B365D),
    ),
    neutral: const Tone(
      fg: Color(0xFF9FB2CB),
      bg: Color(0xFF0D1A2C),
      line: Color(0xFF1E3454),
    ),
  );

  static AppTokens of(BuildContext context) =>
      Theme.of(context).extension<AppTokens>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  AppTokens copyWith() => this;

  // Modes switch outright, as on the website; no token-by-token tween.
  @override
  AppTokens lerp(AppTokens? other, double t) =>
      other == null ? this : (t < 0.5 ? this : other);
}

extension AppTokensX on BuildContext {
  /// `context.tokens.primary`, `context.tokens.success.fg`.
  AppTokens get tokens => AppTokens.of(this);
}
