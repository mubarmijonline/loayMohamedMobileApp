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

class _BrandRefreshState extends State<BrandRefresh> {
  RefreshIndicatorStatus? _status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = _status != null && _status != RefreshIndicatorStatus.done;
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: (s) {
            if (mounted && s != _status) setState(() => _status = s);
          },
          child: widget.child,
        ),
        Positioned(
          top: widget.top + 14,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: AnimatedScale(
                scale: shown ? 1 : 0.4,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(
                  opacity: shown ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Container(
                    width: 46,
                    height: 46,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: t.shadow2,
                    ),
                    child: shown
                        ? const BrandLoader(colors: LogoColors.light)
                        : const SizedBox.shrink(),
                  ),
                ),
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
