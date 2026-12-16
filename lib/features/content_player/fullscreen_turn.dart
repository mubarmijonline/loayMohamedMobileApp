import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full screen for the player screens (a lesson, a question clip).
///
/// On a phone, full screen *is* the phone lying on its side: the button only
/// asks for the turn, and the layout changes once, in the frame the turn
/// arrives. It used to be a flag of its own, changed on the tap and again on
/// the turn, so a portrait layout was drawn on its side in between and the
/// picture jumped three times (owner, 2026-12-16).
///
/// A tablet does not need turning (and Android 16 refuses to turn one), so
/// there the button switches in place.
mixin FullscreenTurn<T extends StatefulWidget> on State<T> {
  bool? _landscape;
  bool _tablet = false;
  bool? _tabletFull;

  /// The status bar's height with the phone upright. The bars come back a
  /// moment after the turn; without this the video would first sit under
  /// them and then drop.
  double _uprightTop = 0;

  /// While the screen turns only the picture is shown: buttons squeezed and
  /// moved on the way are what make a turn look rough. They fade back after.
  bool turning = false;
  Timer? _turnTimer;

  bool get fullscreen =>
      _tablet ? _tabletFull ?? _landscape! : _landscape ?? false;

  /// Room to leave above an upright video.
  double get topInset => _uprightTop;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final first = _landscape == null;
    final turned = !first && landscape != _landscape;
    _landscape = landscape;
    // By the short side: a phone on its side is as wide as a tablet. 600 is
    // where Android 16 stops turning the screen for an app.
    _tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    final top = MediaQuery.paddingOf(context).top;
    if (!landscape) _uprightTop = math.max(_uprightTop, top);
    if (_tablet) _uprightTop = top;
    if (turned || (first && fullscreen)) {
      _setBars();
      if (turned) _hushControls(const Duration(milliseconds: 320));
    }
  }

  @override
  void dispose() {
    _turnTimer?.cancel();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void toggleFullscreen() {
    final full = !fullscreen;
    if (_tablet) {
      setState(() => _tabletFull = full);
      _setBars();
      return;
    }
    // Longer than any phone takes to turn, in case it refuses to.
    setState(() => _hushControls(const Duration(milliseconds: 900)));
    // Leaving, the bars come back while the video still fills the screen, so
    // nothing moves when it lands upright. Entering, they go with the turn.
    if (!full) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(
      full
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    );
  }

  void _setBars() => SystemChrome.setEnabledSystemUIMode(
        fullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );

  void _hushControls(Duration time) {
    turning = true;
    _turnTimer?.cancel();
    _turnTimer = Timer(time, () {
      if (mounted) setState(() => turning = false);
    });
  }
}

/// A control laid over the video: gone while the screen turns, then back.
class TurnFade extends StatelessWidget {
  const TurnFade({super.key, required this.turning, required this.child});

  final bool turning;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: turning,
        child: AnimatedOpacity(
          opacity: turning ? 0 : 1,
          duration: Duration(milliseconds: turning ? 90 : 220),
          curve: Curves.easeOut,
          child: child,
        ),
      );
}

/// What is around an upright video eases in when the phone comes back
/// upright, instead of popping in under the picture.
class EaseIn extends StatelessWidget {
  const EaseIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: child,
      );
}
