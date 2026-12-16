import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/design/layout.dart';

/// Pull to refresh with the Loay mark: a short pull let go early must not
/// leave the mark on screen (it stayed until a full refresh, 2026-12-12).
void main() {
  Future<int Function()> pump(WidgetTester tester) async {
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: BrandRefresh(
            onRefresh: () async => refreshes++,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 30; i++)
                  SizedBox(height: 60, child: Text('row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    return () => refreshes;
  }

  double markOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(BrandRefresh),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('a short pull goes away ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final refreshes = await pump(tester);
      final g = await tester.startGesture(tester.getCenter(find.text('row 2')));
      await g.moveBy(const Offset(0, 30));
      await tester.pump();
      await g.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(markOpacity(tester), 1, reason: 'shown while pulling');
      await g.up();
      await tester.pumpAndSettle();
      expect(markOpacity(tester), 0, reason: 'gone after letting go early');
      expect(refreshes(), 0);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('scrolling down from the top never shows it ($platform)',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final refreshes = await pump(tester);
      final g = await tester.startGesture(tester.getCenter(find.text('row 5')));
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(0, -25));
        await tester.pump(const Duration(milliseconds: 16));
        expect(markOpacity(tester), 0, reason: 'after ${(i + 1) * 25} px');
      }
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
        reason: 'the page did scroll',
      );
      await g.up();
      await tester.pumpAndSettle();
      expect(markOpacity(tester), 0);
      expect(refreshes(), 0);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a full pull refreshes and goes away ($platform)',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final refreshes = await pump(tester);
      await tester.fling(find.text('row 2'), const Offset(0, 400), 1000);
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(refreshes(), 1);
      expect(markOpacity(tester), 0);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
