// Notifications: when the app asks for permission, and what a tapped one
// opens, for a student and for a parent.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/l10n/language.dart';
import 'package:loay_mohamed_elearning/features/notifications/notice_gate.dart';
import 'package:loay_mohamed_elearning/features/notifications/push_service.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/child_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/models.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/repository.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/work_detail_screen.dart';

class _Push extends PushService {
  _Push(super.ref);
  final languages = <bool>[];
  int asked = 0;

  @override
  Future<void> init() async {}
  @override
  Future<void> setLanguage({required bool arabic}) async =>
      languages.add(arabic);
  @override
  Future<void> askPermission(BuildContext context) async => asked++;
}

const _child = ParentChild(id: 's1', name: 'Sara Ahmed', firstName: 'Sara');

Future<ProviderContainer> _show(
  WidgetTester tester, {
  required bool parent,
  bool arabic = false,
  NoticeTap? tap,
}) async {
  final container = ProviderContainer(
    overrides: [
      pushServiceProvider.overrideWith(_Push.new),
      parentArabicProvider.overrideWith((ref) => arabic),
      parentMeProvider.overrideWith(
        (ref) async => const ParentMe(
          id: 'p1',
          name: 'Ahmed',
          phone: '',
          children: [_child],
        ),
      ),
      parentNoticesProvider.overrideWith(
        (ref, id) async => [
          Notice.fromJson(const {
            'id': 'n1',
            'title': 'Exam Grade Is Out',
            'message': 'Sara: "Mock 1", 82/100.',
            'title_ar': 'درجة الامتحان ظهرت',
            'message_ar': 'Sara: "Mock 1"، 82/100.',
            'assignment_id': 'a1',
          }),
          Notice.fromJson(const {'id': 'n2', 'title': 'Old one'}),
        ],
      ),
    ],
  );
  addTearDown(container.dispose);
  container.read(tappedNoticeProvider.notifier).state = tap;
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: NoticeGate(
          parent: parent,
          child: const Scaffold(body: Text('home')),
        ),
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (_) => Text('opened ${s.name}'),
        ),
      ),
    ),
  );
  await tester.pump();
  return container;
}

void main() {
  test('asked again after two weeks, three times at most', () {
    final start = DateTime(2027);
    expect(mayAskAgain(null, start), isTrue);
    var asked = askedAgain(null, start);
    expect(mayAskAgain(asked, start.add(const Duration(days: 13))), isFalse);
    expect(mayAskAgain(asked, start.add(const Duration(days: 15))), isTrue);
    asked = askedAgain(askedAgain(asked, start), start);
    expect(mayAskAgain(asked, start.add(const Duration(days: 99))), isFalse);
  });

  testWidgets('home asks for permission; a student stays in English',
      (tester) async {
    final c = await _show(tester, parent: false, arabic: true);
    final push = c.read(pushServiceProvider) as _Push;
    expect(push.asked, 1);
    expect(push.languages, [false]);
  });

  testWidgets('a parent gets the language they read, also when they change it',
      (tester) async {
    final c = await _show(tester, parent: true, arabic: true);
    c.read(parentArabicProvider.notifier).state = false;
    await tester.pump();
    expect((c.read(pushServiceProvider) as _Push).languages, [true, false]);
  });

  testWidgets('a tap that started the app opens the work once home is there',
      (tester) async {
    final c = await _show(
      tester,
      parent: false,
      tap: const NoticeTap(route: '/assignments/a1'),
    );
    await tester.pumpAndSettle();
    expect(find.text('opened /assignments/a1'), findsOneWidget);
    expect(c.read(tappedNoticeProvider), isNull);
  });

  testWidgets("a parent's tap opens the child's work", (tester) async {
    final c = await _show(tester, parent: true);
    c.read(tappedNoticeProvider.notifier).state =
        const NoticeTap(studentId: 's1', workId: 'a1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
    final page = tester.widget<ParentWorkDetailScreen>(
      find.byType(ParentWorkDetailScreen),
    );
    expect((page.child.id, page.workId), ('s1', 'a1'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('one about no work opens the list; another child opens nothing',
      (tester) async {
    final c = await _show(tester, parent: true);
    c.read(tappedNoticeProvider.notifier).state =
        const NoticeTap(studentId: 'someone else');
    await tester.pumpAndSettle();
    expect(find.text('Exam Grade Is Out'), findsNothing);
    c.read(tappedNoticeProvider.notifier).state =
        const NoticeTap(studentId: 's1');
    await tester.pumpAndSettle();
    expect(find.text('Exam Grade Is Out'), findsOneWidget);
    expect(find.text('Old one'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
  });

  testWidgets('the list is in Arabic for a parent who reads Arabic',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          parentNoticesProvider.overrideWith(
            (ref, id) async => [
              Notice.fromJson(const {
                'id': 'n1',
                'title': 'Exam Grade Is Out',
                'title_ar': 'درجة الامتحان ظهرت',
              }),
            ],
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showParentNotices(context, _child),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('درجة الامتحان ظهرت'), findsOneWidget);
    expect(find.text('Exam Grade Is Out'), findsNothing);
  });
}
