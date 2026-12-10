import 'package:flutter/material.dart';

/// Fixed brand colours, the website's light-mode values (`tokens.ts`).
///
/// These do not follow dark mode. New code uses `context.tokens` instead;
/// these names stay so screens not yet revamped keep compiling and already
/// wear the website's colours.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0F67BC);
  static const Color primaryLight = Color(0xFF4F9AE4);
  static const Color primaryDark = Color(0xFF0A4F9B);
  static const Color primarySurface = Color(0xFFDCEAFF); // tokens.selected

  // The logo's blue.
  static const Color accent = Color(0xFF1174D3);
  static const Color accentLight = Color(0xFF4F9AE4);
  static const Color accentDark = Color(0xFF0A4F9B);

  // Compatibility alias (legacy code referenced AppColors.secondary).
  static const Color secondary = accent;

  // Neutrals
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF2F6FB);
  static const Color divider = Color(0xFFD9E2EE);
  static const Color shadow = Color(0x17163963);

  static const Color textPrimary = Color(0xFF14243D);
  static const Color textSecondary = Color(0xFF55677F);
  static const Color textHint = Color(0xFF73859F);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnAccent = Color(0xFFFFFFFF);

  // Semantic: the website's tone foregrounds and fills.
  static const Color success = Color(0xFF0E7C66);
  static const Color successLight = Color(0xFFE0F4EF);
  static const Color warning = Color(0xFF8F5600);
  static const Color warningLight = Color(0xFFFDF2DC);
  static const Color danger = Color(0xFFB3261E);
  static const Color dangerLight = Color(0xFFFCE9E7);
  static const Color info = Color(0xFF0B57A4);
  static const Color infoLight = Color(0xFFE2EEFF);

  // Status pairs (background, text), from the tones.
  static const Color pendingBg = warningLight;
  static const Color pendingText = warning;
  static const Color approvedBg = successLight;
  static const Color approvedText = success;
  static const Color cancelledBg = Color(0xFFEEF2F7);
  static const Color cancelledText = Color(0xFF55677F);
  static const Color rejectedBg = dangerLight;
  static const Color rejectedText = danger;

  // Legacy ink* aliases kept so older screens keep compiling.
  static const Color ink900 = textPrimary;
  static const Color ink800 = Color(0xFF14243D);
  static const Color ink700 = Color(0xFF55677F);
  static const Color ink500 = textSecondary;
  static const Color ink400 = textHint;
  static const Color ink300 = Color(0xFFD9E2EE);
  static const Color ink200 = divider;
  static const Color ink100 = Color(0xFFEEF3FA);
  static const Color primarySoft = primarySurface;

  // Gradients: the website's hero wash (light), 135deg.
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment(-0.7071, 0.7071),
    end: Alignment(0.7071, -0.7071),
    colors: [Color(0xFF163963), Color(0xFF12406F), Color(0xFF1174D3)],
    stops: [0, 0.48, 1],
  );

  static const LinearGradient accentGradient = primaryGradient;
  static const LinearGradient splashGradient = primaryGradient;

  /// Soft tint for thumbnails and resume cards.
  static const LinearGradient lavenderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE9F1FB), Color(0xFFDCEAFF)],
  );

  static const LinearGradient brandGradient = primaryGradient;
  static const LinearGradient blueGradient = primaryGradient;
  static const LinearGradient cyanGradient = primaryGradient;

  /// The logo navy.
  static const Color brandNavy = Color(0xFF163963);
  static const Color brandNavyDark = Color(0xFF071A33);
  static const LinearGradient authBackgroundGradient = primaryGradient;
}
