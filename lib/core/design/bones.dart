import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'tokens.dart';

/// Loading, drawn as the page itself: [child] is the real section built from
/// sample data, shown as grey shapes while [loading], then the real thing in
/// the same place. Nothing jumps, because both are laid out by the same
/// widgets (owner, 2026-12-16: the grey boxes looked nothing like the page
/// that replaced them).
///
/// The sample data is in `features/_shared/samples.dart` and
/// `features/parent/portal/samples.dart`.
class Bones extends StatelessWidget {
  const Bones({
    super.key,
    this.loading = true,
    this.resize = true,
    required this.child,
  });

  final bool loading;

  /// Ease a difference in height (a list shorter or longer than the sample).
  /// Off inside a grid, whose rows take their height from the tallest tile.
  final bool resize;
  final Widget child;

  static const _time = Duration(milliseconds: 240);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final still = MediaQuery.disableAnimationsOf(context);
    final swap = AnimatedSwitcher(
      duration: still ? Duration.zero : _time,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.topStart,
        children: [
          // Leaving shapes fade over the page and do not size it.
          for (final p in previous)
            PositionedDirectional(
              top: 0,
              start: 0,
              end: 0,
              child: p,
            ),
          if (current != null) current,
        ],
      ),
      child: KeyedSubtree(
        key: ValueKey(loading),
        child: loading
            ? ExcludeSemantics(
                child: Skeletonizer(
                  effect: still
                      ? SolidColorEffect(color: t.surface2)
                      : ShimmerEffect(
                          baseColor: t.surface2,
                          highlightColor: t.hover,
                          duration: const Duration(milliseconds: 1400),
                        ),
                  child: child,
                ),
              )
            : child,
      ),
    );
    if (!resize) return swap;
    return AnimatedSize(
      duration: still ? Duration.zero : _time,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: swap,
    );
  }
}

/// Drawn as a loading shape right now: a ring, bar or chart then shows its
/// empty track, never a made-up value.
bool isBones(BuildContext context) =>
    Skeletonizer.maybeOf(context)?.enabled ?? false;

/// A hero's bold line while its numbers load: the room it will take, empty.
const kStatPending = ' ';
