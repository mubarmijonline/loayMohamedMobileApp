import 'package:flutter/material.dart';

import 'tokens.dart';

/// The website's type: one face, Google Sans, bundled in `assets/fonts/`.
///
/// Sizes follow the website's `theme.ts` (h1 2.25rem ... caption 0.75rem at a
/// 16 px root), weight 500 for headings, no letter-spacing, no uppercase
/// buttons. Numbers that line up (marks, totals) use [tabular].
class AppTypography {
  AppTypography._();

  static const String fontFamily = 'GoogleSans';

  /// Google Sans has no Arabic glyphs; an Arabic name or message falls back
  /// per glyph to the phone's own Arabic font (as the website falls back to
  /// the browser's), so nothing is downloaded at run time.
  static const List<String> fallbacks = [
    'Apple Color Emoji',
    'Noto Color Emoji',
  ];

  /// Figures that line up in columns.
  static const tabular = [FontFeature.tabularFigures()];

  /// Small uppercase label, as the website's table heads.
  static TextStyle kicker({Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.96,
        height: 1.35,
        color: color,
      );

  static TextTheme build(Brightness brightness) {
    final t = brightness == Brightness.dark ? AppTokens.dark : AppTokens.light;
    TextStyle s(double size, FontWeight w, double h) => TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fallbacks,
          fontSize: size,
          fontWeight: w,
          height: h,
          letterSpacing: 0,
          color: t.text,
        );
    return TextTheme(
      displayLarge: s(44, FontWeight.w500, 1.1),
      displayMedium: s(40, FontWeight.w500, 1.12),
      displaySmall: s(36, FontWeight.w500, 1.15), // h1
      headlineLarge: s(32, FontWeight.w500, 1.2),
      headlineMedium: s(28, FontWeight.w500, 1.2), // h2
      headlineSmall: s(24, FontWeight.w500, 1.25), // h3
      titleLarge: s(20, FontWeight.w500, 1.3), // h4
      titleMedium: s(18, FontWeight.w500, 1.3), // h5
      titleSmall: s(16, FontWeight.w500, 1.35), // h6
      bodyLarge: s(15, FontWeight.w400, 1.5), // body1
      bodyMedium: s(14, FontWeight.w400, 1.5), // body2
      bodySmall: s(12, FontWeight.w400, 1.35), // caption
      labelLarge: s(15, FontWeight.w600, 1.3), // buttons
      labelMedium: s(13, FontWeight.w600, 1.3), // chips
      labelSmall: s(11, FontWeight.w500, 1.3), // nav labels
    ).apply(
      bodyColor: t.text,
      displayColor: t.text,
    );
  }
}
