import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_typography.dart';
import 'surfaces.dart';
import 'tokens.dart';

/// The website's theme (`theme.ts`) for Material widgets, in both modes.
///
/// Scaffolds are transparent: each page's ground is the [MathsBackdrop] the
/// page transition brings with it. Cards and bars are glass, buttons and
/// fields have the website's radii, chips are the website's tone pills.
class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(AppTokens.light);
  static ThemeData dark() => _build(AppTokens.dark);

  static ThemeData _build(AppTokens t) {
    final brightness = t.isDark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: t.primary,
      onPrimary: t.onPrimary,
      primaryContainer: t.selected,
      onPrimaryContainer: t.selectedText,
      secondary: t.primaryDark,
      onSecondary: t.onPrimary,
      tertiary: t.success.fg,
      onTertiary: t.onTone,
      error: t.danger.fg,
      onError: t.onTone,
      errorContainer: t.danger.bg,
      onErrorContainer: t.danger.fg,
      surface: t.surface,
      onSurface: t.text,
      onSurfaceVariant: t.textSecondary,
      surfaceContainerLowest: t.surface,
      surfaceContainerLow: t.surface,
      surfaceContainer: t.surface2,
      surfaceContainerHigh: t.surface2,
      surfaceContainerHighest: t.surface2,
      outline: t.border,
      outlineVariant: t.border,
      shadow: Colors.black,
      inverseSurface: t.isDark ? t.surface2 : Brand.navy,
      onInverseSurface: t.isDark ? t.text : Colors.white,
      surfaceTint: Colors.transparent,
    );
    final text = AppTypography.build(brightness);
    final r10 = BorderRadius.circular(10);
    final r12 = BorderRadius.circular(12);
    final r16 = BorderRadius.circular(16);
    const fieldPad = EdgeInsets.symmetric(horizontal: 14, vertical: 14);

    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: r10,
          borderSide: BorderSide(color: c, width: w),
        );

    // Every platform keeps its own transition; each page brings its backdrop.
    const platform = PageTransitionsTheme();
    final transitions = PageTransitionsTheme(
      builders: {
        for (final e in platform.builders.entries)
          e.key: BackdropPageTransitionsBuilder(e.value),
        TargetPlatform.iOS: const BackdropPageTransitionsBuilder(
          CupertinoPageTransitionsBuilder(),
        ),
      },
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [t],
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fallbacks,
      textTheme: text,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: t.surface,
      dividerColor: t.border,
      hoverColor: t.hover,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: transitions,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: t.text,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: t.text),
        systemOverlayStyle:
            t.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: t.glass,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: r16,
          side: BorderSide(color: t.glassBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: t.onPrimary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: r10),
          textStyle: text.labelLarge,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: t.onPrimary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: r10),
          textStyle: text.labelLarge,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.primary,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: r10),
          side: BorderSide(color: t.border),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.primary,
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: r10),
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: t.text,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: r10),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.primary : t.textSecondary,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? t.primary : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(t.onPrimary),
        side: BorderSide(color: t.textSecondary, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.onPrimary : t.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.primary : t.border,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.isDark ? t.surface2 : t.surface,
        contentPadding: fieldPad,
        hintStyle: text.bodyLarge?.copyWith(color: t.textDisabled),
        labelStyle: text.bodyLarge?.copyWith(color: t.textSecondary),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: t.primary),
        prefixIconColor: t.textSecondary,
        suffixIconColor: t.textSecondary,
        border: field(t.border),
        enabledBorder: field(t.border),
        focusedBorder: field(t.primary, 2),
        errorBorder: field(t.danger.fg),
        focusedErrorBorder: field(t.danger.fg, 2),
        errorStyle: text.bodySmall?.copyWith(color: t.danger.fg),
      ),
      dividerTheme: DividerThemeData(color: t.border, space: 1, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: t.surface2,
        selectedColor: t.selected,
        side: BorderSide(color: t.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: text.labelMedium?.copyWith(color: t.text),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: t.selectedText),
        checkmarkColor: t.selectedText,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? t.selected : t.glass,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? t.selectedText
                : t.textSecondary,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: t.border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: r10),
          ),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: t.selected,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall?.copyWith(
            color: s.contains(WidgetState.selected)
                ? t.selectedText
                : t.textSecondary,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? t.selectedText
                : t.textSecondary,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: t.selected,
        selectedIconTheme: IconThemeData(color: t.selectedText),
        unselectedIconTheme: IconThemeData(color: t.textSecondary),
        selectedLabelTextStyle:
            text.labelMedium?.copyWith(color: t.selectedText),
        unselectedLabelTextStyle:
            text.labelMedium?.copyWith(color: t.textSecondary),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: t.primary,
        linearTrackColor: t.surface2,
        circularTrackColor: t.surface2,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.isDark ? t.surface : t.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: r16,
          side: BorderSide(color: t.glassBorder),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge?.copyWith(color: t.textSecondary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        showDragHandle: true,
        dragHandleColor: t.border,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: r12,
          side: BorderSide(color: t.glassBorder),
        ),
        textStyle: text.bodyLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.isDark ? t.surface2 : Brand.navy,
        contentTextStyle:
            text.bodyMedium?.copyWith(color: t.isDark ? t.text : Colors.white),
        actionTextColor: t.isDark ? t.primary : const Color(0xFFA8CEFF),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: r12),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: t.isDark ? t.surface2 : Brand.navy,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: t.border),
        ),
        textStyle: text.bodySmall
            ?.copyWith(color: t.isDark ? t.text : Colors.white),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: t.primary,
        unselectedLabelColor: t.textSecondary,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: t.primary, width: 3),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.textSecondary,
        textColor: t.text,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: t.textSecondary),
        shape: RoundedRectangleBorder(borderRadius: r12),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.primary,
        foregroundColor: t.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: r16),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: t.danger.fg,
        textColor: t.onTone,
      ),
    );
  }
}
