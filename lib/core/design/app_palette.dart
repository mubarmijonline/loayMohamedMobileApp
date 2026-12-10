import 'package:flutter/material.dart';

import 'tokens.dart';

/// Surface and text colours that resolve against the active brightness.
///
/// [AppColors] is a set of `static const` light-mode values, so a widget that
/// paints `AppColors.surface` renders white whatever the theme says. That is
/// why dark mode was broken across most of the app rather than on a few
/// screens: Material's own widgets flipped, ~370 hardcoded colours did not,
/// and the mismatch showed up as light cards stranded on a dark scaffold and,
/// where a painted surface met themed text, white on white.
///
/// The light palette below is defined **by reference to the existing
/// constants**, not by copying their hex values. Swapping a widget from
/// `AppColors.surface` to `context.palette.surface` therefore cannot change
/// anything in light mode — that is enforced by a test, and it is the property
/// that makes this refactor safe to do screen by screen.
@immutable
class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceTinted,
    required this.divider,
    required this.shadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.onBrand,
    required this.successBg,
    required this.warningBg,
    required this.dangerBg,
    required this.infoBg,
    required this.isDark,
  });

  /// Scaffold / page background.
  final Color background;

  /// Cards, sheets, list rows — anything that sits above [background].
  final Color surface;

  /// A surface that must read as raised *above* [surface] (nested cards,
  /// menus). In light mode this is white-on-grey; in dark, lighter navy.
  final Color surfaceAlt;

  /// Tinted fill for chips, icon tiles and inactive segments.
  final Color surfaceTinted;

  final Color divider;
  final Color shadow;

  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;

  /// Text/icon colour on a brand-navy field. Constant across both modes —
  /// the navy header is navy in either theme.
  final Color onBrand;

  /// Soft semantic fills behind status badges. The foreground stays
  /// [AppColors.success] etc., which carries enough contrast on both.
  final Color successBg;
  final Color warningBg;
  final Color dangerBg;
  final Color infoBg;

  final bool isDark;

  /// The website's tokens, so screens on `context.palette` follow them.
  static AppPalette _from(AppTokens t) => AppPalette(
        background: t.bg,
        surface: t.surface,
        surfaceAlt: t.surface2,
        surfaceTinted: t.selected,
        divider: t.border,
        shadow: t.shadowCard.first.color,
        textPrimary: t.text,
        textSecondary: t.textSecondary,
        textHint: t.textDisabled,
        onBrand: t.onHero,
        successBg: t.success.bg,
        warningBg: t.warning.bg,
        dangerBg: t.danger.bg,
        infoBg: t.info.bg,
        isDark: t.isDark,
      );

  static final light = _from(AppTokens.light);
  static final dark = _from(AppTokens.dark);

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

extension AppPaletteX on BuildContext {
  /// `context.palette.surface` — the adaptive replacement for
  /// `AppColors.surface` and friends.
  AppPalette get palette => AppPalette.of(this);
}
