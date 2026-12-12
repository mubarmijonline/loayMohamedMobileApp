import 'package:flutter/widgets.dart';

/// Builds with `near: false` until this spot comes within about a screen
/// and a half of the visible part of the page, then `near: true` for good.
///
/// The lesson lists build every card at once (a Column inside the page's
/// scroll), so a picture asked for in build was asked for every lesson in
/// the list together. Behind this a card asks only when it is close, as the
/// website has done since 10 Dec (150% ahead, milestone 80).
class NearScreen extends StatefulWidget {
  const NearScreen({super.key, required this.builder});

  final Widget Function(BuildContext context, bool near) builder;

  /// How far beyond the visible part counts as near, in screen heights.
  static const ahead = 1.5;

  @override
  State<NearScreen> createState() => _NearScreenState();
}

class _NearScreenState extends State<NearScreen> {
  ScrollPosition? _position;
  ScrollableState? _scrollable;
  bool _near = false;
  double? _checkedAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_near) return;
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (scrollable?.position != _position) {
      _position?.removeListener(_onScroll);
      _scrollable = scrollable;
      _position = scrollable?.position;
      _position?.addListener(_onScroll);
    }
    _checkSoon();
  }

  @override
  void dispose() {
    _position?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    // Every card listens; look again only after a real move.
    final at = _position?.pixels ?? 0;
    if (_checkedAt != null && (at - _checkedAt!).abs() < 80) return;
    _check();
  }

  void _checkSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());

  void _check() {
    if (_near || !mounted) return;
    final box = context.findRenderObject();
    final view = _scrollable?.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    if (view is! RenderBox || !view.hasSize) {
      // Not in a scrolling page: it is on screen.
      _becomeNear();
      return;
    }
    _checkedAt = _position?.pixels;
    final top =
        box.localToGlobal(Offset.zero).dy - view.localToGlobal(Offset.zero).dy;
    final h = view.size.height;
    if (top < h * (1 + NearScreen.ahead) &&
        top + box.size.height > -h * NearScreen.ahead) {
      _becomeNear();
    }
  }

  void _becomeNear() {
    _position?.removeListener(_onScroll);
    _position = null;
    setState(() => _near = true);
  }

  @override
  Widget build(BuildContext context) {
    // A section opened above can move this card into view without a scroll.
    if (!_near) _checkSoon();
    return widget.builder(context, _near);
  }
}
