import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_colors.dart';
import 'package:loay_mohamed_elearning/core/design/app_palette.dart';
import 'package:loay_mohamed_elearning/core/design/tokens.dart';

/// The palette is the website's tokens (`tokens.dart`, copied from the
/// portal's `tokens.ts`), and the fixed `AppColors` constants older screens
/// still use are the same light values, so a screen reads the same whichever
/// it uses.
void main() {
  group('light mode is the website\'s', () {
    test('every light palette colour is the website token', () {
      final p = AppPalette.light;
      final t = AppTokens.light;
      expect(p.background, t.bg);
      expect(p.surface, t.surface);
      expect(p.surfaceAlt, t.surface2);
      expect(p.surfaceTinted, t.selected);
      expect(p.divider, t.border);
      expect(p.textPrimary, t.text);
      expect(p.textSecondary, t.textSecondary);
      expect(p.textHint, t.textDisabled);
      expect(p.successBg, t.success.bg);
      expect(p.warningBg, t.warning.bg);
      expect(p.dangerBg, t.danger.bg);
      expect(p.infoBg, t.info.bg);
      expect(p.isDark, isFalse);
    });

    test('the fixed AppColors match the same tokens', () {
      final t = AppTokens.light;
      expect(AppColors.background, t.bg);
      expect(AppColors.surface, t.surface);
      expect(AppColors.divider, t.border);
      expect(AppColors.textPrimary, t.text);
      expect(AppColors.textSecondary, t.textSecondary);
      expect(AppColors.textHint, t.textDisabled);
      expect(AppColors.primary, t.primary);
      expect(AppColors.primarySurface, t.selected);
      expect(AppColors.success, t.success.fg);
      expect(AppColors.successLight, t.success.bg);
      expect(AppColors.warning, t.warning.fg);
      expect(AppColors.danger, t.danger.fg);
      expect(AppColors.info, t.info.fg);
    });
  });

  group('dark mode is actually dark', () {
    test('surfaces step upward from the background', () {
      final p = AppPalette.dark;
      double lum(Color c) => c.computeLuminance();
      expect(
        lum(p.background),
        lessThan(lum(p.surface)),
        reason: 'a card must read above the scaffold without a border',
      );
      expect(lum(p.surface), lessThan(lum(p.surfaceAlt)));
      expect(lum(p.surfaceAlt), lessThan(lum(p.surfaceTinted)));
      expect(lum(p.background), lessThan(0.05));
    });

    test('text carries enough contrast against its surface', () {
      final p = AppPalette.dark;
      // WCAG AA for body text is 4.5:1; large/secondary text 3:1.
      double ratio(Color fg, Color bg) {
        final a = fg.computeLuminance();
        final b = bg.computeLuminance();
        final hi = a > b ? a : b;
        final lo = a > b ? b : a;
        return (hi + 0.05) / (lo + 0.05);
      }

      expect(ratio(p.textPrimary, p.surface), greaterThan(4.5));
      expect(ratio(p.textPrimary, p.background), greaterThan(4.5));
      expect(ratio(p.textSecondary, p.surface), greaterThan(3.0));
      expect(ratio(p.textPrimary, p.surfaceAlt), greaterThan(4.5));
    });

    test('text is never the pure white that haloes on OLED', () {
      expect(AppPalette.dark.textPrimary, isNot(const Color(0xFFFFFFFF)));
    });

    test('semantic fills are dark, not the near-white light pastels', () {
      final p = AppPalette.dark;
      for (final c in [p.successBg, p.warningBg, p.dangerBg, p.infoBg]) {
        expect(
          c.computeLuminance(),
          lessThan(0.05),
          reason: 'a pastel would blaze on a dark card',
        );
      }
    });
  });

  group('resolution follows the theme, not the platform', () {
    testWidgets('of() picks dark under a dark theme', (tester) async {
      late AppPalette seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (c) {
              seen = c.palette;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen.isDark, isTrue);
      expect(seen.surface, AppPalette.dark.surface);
    });

    testWidgets('of() picks light under a light theme', (tester) async {
      late AppPalette seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.light),
          home: Builder(
            builder: (c) {
              seen = c.palette;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen.isDark, isFalse);
      expect(seen.surface, AppColors.surface);
    });

    testWidgets(
        'a locally overridden light theme wins, as the auth screens '
        'rely on', (tester) async {
      // Login/register/OTP pin themselves to light with a nested Theme. That
      // must keep working — they are a branded surface, not a themed one.
      late AppPalette seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Theme(
            data: ThemeData(brightness: Brightness.light),
            child: Builder(
              builder: (c) {
                seen = c.palette;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(seen.isDark, isFalse);
    });
  });
}
