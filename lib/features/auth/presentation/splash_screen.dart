import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/assets.dart';
import '../../../core/design/brand_loader.dart';
import '../../../core/design/tokens.dart';

/// Brand splash, shown while the session is resolved.
///
/// The website's brand wash (the gradient behind every page hero), Mr. Loay's
/// portrait and our mark. The iOS launch screen is this same page drawn as
/// images (LaunchGradient, LaunchPortrait, LaunchHeader in Assets.xcassets,
/// made from [SplashHeader] by test/tool/launch_assets_test.dart), so the
/// handover from the phone's launch image to the app does not move or flash:
/// nothing here fades or slides in. Both images are bundled; nothing waits
/// on the network.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  /// The portrait's height as a share of the screen; the launch screen's
  /// storyboard uses the same share.
  static const portraitShare = 0.58;

  /// Where the header sits in the safe area (Alignment y); the storyboard
  /// places it the same way.
  static const headerAlignY = -0.62;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final size = MediaQuery.sizeOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: t.heroGradient),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The portrait, bled off the bottom so it reads as a standing
              // figure rather than a floating cut-out.
              Align(
                alignment: Alignment.bottomCenter,
                child: Image.asset(
                  AppAssets.heroFor(size.width),
                  height: size.height * portraitShare,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                  // A missing asset must never be a blank launch screen.
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const SafeArea(
                child: Align(
                  alignment: Alignment(0, headerAlignY),
                  child: SplashHeader(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The logo card, Mr. Loay's name and the subjects. [animated] false draws
/// the finished logo still, as the launch screen's image of it.
class SplashHeader extends StatelessWidget {
  const SplashHeader({super.key, this.animated = true});

  final bool animated;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: animated ? t.shadow2 : null,
          ),
          // The logo says hello (the plus turns, the minus winks) and keeps
          // breathing while the session is resolved; no spinner is needed.
          child: animated
              ? const BrandIntro(size: 96, colors: LogoColors.light)
              : SizedBox.square(
                  dimension: 96,
                  child: CustomPaint(
                    painter: LogoPainter(
                      const LogoFrame(text: 1),
                      LogoColors.light,
                      withText: true,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 16),
        Text(
          'Mr. Loay Motawie',
          style: text.headlineSmall?.copyWith(color: t.onHero),
        ),
        const SizedBox(height: 4),
        Text(
          'IGCSE • CNISE Mathematics',
          style: text.bodyLarge?.copyWith(color: t.onHeroMuted),
        ),
      ],
    );
  }
}
