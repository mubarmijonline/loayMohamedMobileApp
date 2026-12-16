import 'package:flutter/material.dart';

import 'surfaces.dart';
import 'brand_loader.dart';
import 'tokens.dart';

/// Layout pieces every revamped screen uses, so phone and tablet behave the
/// same way everywhere.

/// Phone up to this width; a side rail and wider grids above it.
const double kTabletBreakpoint = 720;

/// Content never stretches wider than this on a big tablet.
const double kMaxContentWidth = 1100;

bool isTablet(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kTabletBreakpoint;

/// A page's scrolling column: clear of the bars (the shell's glass bars set
/// the insets), the website's 16 px gutter on a phone and 24 px on a tablet,
/// capped at [kMaxContentWidth], with pull to refresh.
class PageScroll extends StatelessWidget {
  const PageScroll({
    super.key,
    required this.children,
    this.onRefresh,
    this.gap = 16,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  /// Space between children.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final side = isTablet(context) ? 24.0 : 16.0;
    final list = ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(side, pad.top + 16, side, pad.bottom + 28),
      itemCount: children.length,
      separatorBuilder: (_, __) => SizedBox(height: gap),
      // Full column width up to the cap; Center alone would let a child
      // shrink to its content.
      itemBuilder: (_, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
          child: SizedBox(width: double.infinity, child: children[i]),
        ),
      ),
    );
    final refresh = onRefresh;
    if (refresh == null) return list;
    return BrandRefresh(onRefresh: refresh, top: pad.top, child: list);
  }
}

/// Pull to refresh with the moving Loay mark in place of the spinning
/// circle: it drops in on a white disc as the page is pulled and keeps
/// moving until the refresh is done.
class BrandRefresh extends StatefulWidget {
  const BrandRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.top = 0,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  /// Where the page's content starts (under a glass app bar).
  final double top;

  @override
  State<BrandRefresh> createState() => _BrandRefreshState();
}

/// Pull to refresh with the Loay mark (owner, 2026-12-12): as the page is
/// pulled the mark is drawn part by part (plus, minus, smile); pulled far
/// enough it is whole, and on letting go it moves while the page reloads.
/// A short pull let go early simply goes away.
class _BrandRefreshState extends State<BrandRefresh> {
  RefreshIndicatorStatus? _status;

  /// How far the pull has got, 0..1 (1: far enough to reload). Kept apart
  /// from the page so following the finger repaints only the mark.
  final _pull = ValueNotifier<double>(0);
  double? _dragged;

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  // The refresh indicator reports drag, armed, snap, refresh, then done or
  // canceled, and never the idle state after them; done and canceled both
  // mean the mark goes. It reports drag for any scroll that starts at the top
  // edge, also one going down the page, so a drag counts only once the page
  // has really been pulled.
  bool _shownAt(double pull) => switch (_status) {
        RefreshIndicatorStatus.drag => pull > 0.08,
        RefreshIndicatorStatus.armed ||
        RefreshIndicatorStatus.snap ||
        RefreshIndicatorStatus.refresh =>
          true,
        _ => false,
      };

  bool get _loading =>
      _status == RefreshIndicatorStatus.snap ||
      _status == RefreshIndicatorStatus.refresh;

  /// Measures the pull as the refresh indicator does: the overscroll past
  /// the top, against a sixth of the page's height for a full pull.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _dragged =
          n.dragDetails != null && n.metrics.extentBefore == 0 ? 0 : null;
    } else if (_dragged != null) {
      if (n is ScrollUpdateNotification) {
        _dragged = _dragged! - (n.scrollDelta ?? 0);
      } else if (n is OverscrollNotification) {
        _dragged = _dragged! - n.overscroll;
      } else if (n is ScrollEndNotification) {
        _dragged = null;
      }
      if (_dragged != null) {
        final full = n.metrics.viewportDimension / 6;
        _pull.value = (_dragged! / full).clamp(0.0, 1.0);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: (s) {
            if (!mounted || s == _status) return;
            setState(() => _status = s);
            if (s == RefreshIndicatorStatus.canceled ||
                s == RefreshIndicatorStatus.done) {
              _pull.value = 0;
            }
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.child,
          ),
        ),
        Positioned(
          top: widget.top + 10,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: ValueListenableBuilder<double>(
                valueListenable: _pull,
                builder: (context, p, _) {
                  final shown = _shownAt(p);
                  // Comes down with the finger, then rests while loading.
                  final drop = _loading ? 18.0 : 18 * p;
                  return Transform.translate(
                    offset: Offset(0, drop),
                    child: AnimatedOpacity(
                      opacity: shown ? 1 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: AnimatedScale(
                        scale: shown ? 1 : 0.6,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        child: Container(
                          width: 46,
                          height: 46,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: dark ? t.surface2 : t.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: t.border),
                            boxShadow: t.shadow2,
                          ),
                          child: !shown
                              ? const SizedBox.shrink()
                              : _loading
                                  ? const BrandLoader(from: 0.55)
                                  : CustomPaint(
                                      painter: LogoPainter(
                                        pullFrame(p),
                                        LogoColors.of(context),
                                      ),
                                    ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A glass card with a heading row: "My Courses  [1 total]", "Upcoming
/// Assignments   See all".
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 20),
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Glass(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Lays children out in equal columns: [phone] across on a phone, [tablet]
/// across on a tablet. Rows take the height of their tallest child.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.phone = 2,
    this.tablet = 4,
    this.gap = 12,
  });

  final List<Widget> children;
  final int phone;
  final int tablet;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final cols = isTablet(context) ? tablet : phone;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += cols) {
      final row = children.sublist(i, (i + cols).clamp(0, children.length));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < cols; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: j < row.length ? row[j] : const SizedBox()),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          rows[i],
        ],
      ],
    );
  }
}

/// The small muted line under a title: "IGCSE Maths 4MA1 - Group A".
class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key, this.maxLines = 1, this.color});

  final String text;
  final int maxLines;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: color ?? context.tokens.textSecondary),
      );
}
