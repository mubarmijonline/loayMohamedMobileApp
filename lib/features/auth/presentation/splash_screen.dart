import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/assets.dart';
import '../../../core/design/tokens.dart';

/// Brand splash, shown while the session is resolved.
///
/// The website's brand wash (the gradient behind every page hero), Mr. Loay's
/// portrait and our mark, so the app is recognisably the same product from
/// the first frame. Dark navy at the top, as the iOS launch screen, so the
/// handover does not flash. Both images are bundled; nothing waits on the
/// network.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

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
                  height: size.height * 0.58,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                  // A missing asset must never be a blank launch screen.
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ).animate().fadeIn(duration: 400.ms).slideY(
                    begin: 0.04,
                    end: 0,
                    duration: 500.ms,
                    curve: Curves.easeOut,
                  ),
              SafeArea(
                child: Align(
                  alignment: const Alignment(0, -0.62),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: t.shadow2,
                        ),
                        child: Image.asset(
                          AppAssets.logo,
                          width: 76,
                          filterQuality: FilterQuality.high,
                          semanticLabel: 'Loay',
                          errorBuilder: (_, __, ___) => Icon(
                            Icons.school_rounded,
                            size: 64,
                            color: t.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Mr. Loay Motawie',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(color: t.onHero),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'IGCSE • CNISE Mathematics',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: t.onHeroMuted),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: t.onHero,
                        ),
                      ),
                    ],
                  ).animate().fadeIn(duration: 350.ms),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
