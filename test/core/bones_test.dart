import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/design/bones.dart';
import 'package:loay_mohamed_elearning/features/dashboard/dashboard_screen.dart';

void main() {
  Widget page(bool loading, {int rows = 3}) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: [
              Bones(
                loading: loading,
                child: Column(
                  children: [
                    for (var i = 0; i < rows; i++)
                      ListTile(title: Text(loading ? 'sample' : 'real $i')),
                  ],
                ),
              ),
              const Text('what is under it'),
            ],
          ),
        ),
      );

  testWidgets('what is under a loading section does not move when it loads',
      (tester) async {
    await tester.pumpWidget(page(true));
    await tester.pump(const Duration(milliseconds: 50));
    final under = find.text('what is under it');
    final at = tester.getTopLeft(under);
    await tester.pumpWidget(page(false));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      expect(tester.getTopLeft(under), at);
    }
    await tester.pumpAndSettle();
    expect(find.text('real 0'), findsOneWidget);
    expect(find.text('sample'), findsNothing);
  });

  testWidgets('a different length eases instead of jumping', (tester) async {
    await tester.pumpWidget(page(true));
    final under = find.text('what is under it');
    final from = tester.getTopLeft(under).dy;
    await tester.pumpWidget(page(false, rows: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final mid = tester.getTopLeft(under).dy;
    await tester.pumpAndSettle();
    final to = tester.getTopLeft(under).dy;
    expect(mid, greaterThan(from));
    expect(mid, lessThan(to));
  });

  testWidgets('made-up content is never read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(page(true));
    expect(find.bySemanticsLabel('sample'), findsNothing);
    semantics.dispose();
  });

  test('Home remembers its own shape, and survives a bad note', () {
    const s = HomeShape(
      courses: 2,
      exam: 0,
      work: 5,
      library: 1,
      notifications: 0,
    );
    expect('${HomeShape.parse('$s')}', '$s');
    expect('${HomeShape.parse('rubbish')}', '${const HomeShape()}');
    expect('${HomeShape.parse(null)}', '${const HomeShape()}');
  });
}
