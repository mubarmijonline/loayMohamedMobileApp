// Attendance check-in (milestone 07), the website's course list and the
// website's profile (milestone 09), all reached through /api/v1/web/.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/env/app_env.dart';
import 'package:loay_mohamed_elearning/core/network/api_client.dart';
import 'package:loay_mohamed_elearning/core/providers.dart';
import 'package:loay_mohamed_elearning/core/storage/secure_token_store.dart';
import 'package:loay_mohamed_elearning/features/attendance/attend_screen.dart';
import 'package:loay_mohamed_elearning/features/attendance/checkin.dart';
import 'package:loay_mohamed_elearning/features/profile/web_profile.dart';
import 'package:loay_mohamed_elearning/features/subjects/web_courses.dart';

class _Tokens implements SecureTokenStore {
  @override
  Future<void> clear() async {}
  @override
  bool get isEphemeral => false;
  @override
  Future<TokenBundle?> read() async =>
      const TokenBundle(accessToken: 'a', refreshToken: 'r');
  @override
  Future<void> save(TokenBundle b) async {}
}

/// Answers like the website routes, and records what was asked.
class _Server implements HttpClientAdapter {
  final requests = <(String, String, Object?)>[];
  int status = 200;
  Object body = {'success': true, 'data': <Object>[]};

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<List<int>>? stream,
    Future<void>? cancel,
  ) async {
    final raw = stream == null
        ? ''
        : utf8.decode((await stream.toList()).expand((c) => c).toList());
    requests.add((o.method, o.path, raw.isEmpty ? null : jsonDecode(raw)));
    final open = o.path.endsWith('/checkins/open');
    return ResponseBody.fromString(
      jsonEncode(
        open
            ? {
                'success': true,
                'data': [
                  {
                    'session_id': 's1',
                    'class_id': 'c1',
                    'class_name': 'Group A',
                    'title': 'Lesson 12',
                    'checked_in': false,
                  },
                ],
              }
            : body,
      ),
      open ? 200 : status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Lets the pretend server answer: real I/O, so outside fake time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    // Dio's own timers run on the test's fake clock: move it on as well.
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => AppEnv.load(Flavor.dev));

  group('check-in', () {
    test('an open lesson reads as the website sends it', () {
      final rows = OpenCheckin.listFrom([
        {
          'session_id': 's1',
          'class_id': 'c1',
          'class_name': 'Group A',
          'title': '',
          'opened_at': '2026-12-10T09:00:00Z',
          'checked_in': true,
        },
        'junk',
      ]);
      expect(rows, hasLength(1));
      expect(rows.single.title, 'Session', reason: 'an untitled lesson');
      expect(rows.single.checkedIn, isTrue);
      expect(rows.single.openedAt, DateTime.utc(2026, 12, 10, 9));
    });

    test('a result says present or late, and whether it was already in', () {
      final r = CheckinResult.fromJson({
        'status': 'late',
        'already': true,
        'session_title': 'Lesson 12',
        'class_name': 'Group A',
        'checked_in_at': '2026-12-10T09:20:00Z',
      });
      expect(r.isLate, isTrue);
      expect(r.already, isTrue);
      expect(r.checkedInAt, DateTime.utc(2026, 12, 10, 9, 20));
    });

    test('a typed code keeps six letters and digits, upper-cased', () {
      expect(normaliseCheckinCode('ab-c 12d9x'), 'ABC12D');
      expect(normaliseCheckinCode('k7'), 'K7');
    });

    test('the token comes out of the QR link in any form', () {
      expect(checkinTokenFrom('abc.DEF_1'), 'abc.DEF_1');
      expect(
        checkinTokenFrom(
          'https://loaymotawie.com/student/app/attend/t0k.en?x=1',
        ),
        't0k.en',
      );
      expect(checkinTokenFrom('/student/app/attend/t0k'), 't0k');
      expect(checkinTokenFrom('https://example.com/other'), isNull);
      expect(checkinTokenFrom('  '), isNull);
    });
  });

  group('courses', () {
    test('awaiting courses, the board and past papers come through', () {
      final list = WebCourse.listFrom([
        {
          '_id': 'c1',
          'name': 'Group A',
          'board': 'Edexcel',
          'exam_board': 'june_2027',
          'homework_done': 9,
          'homework_total': 12,
          'past_paper_total': 30,
          'past_paper_watched': 8,
          'past_paper_percent': 27,
          'completion_percent': 64.4,
          'is_active': true,
        },
        {
          '_id': 'c2',
          'name': 'Group B',
          'awaiting_approval': true,
          'registered_at': '2026-12-01T10:00:00Z',
        },
      ]);
      expect(list.first.boardName, 'Pearson Edexcel');
      expect(
        boardMarkAsset(list.first.board),
        'assets/images/boards/edexcel.png',
      );
      expect(list.first.completionPercent, 64);
      expect(list.first.pastPaperPercent, 27);
      expect(list.last.awaitingApproval, isTrue);
      expect(list.last.registeredAt, DateTime.utc(2026, 12, 1, 10));
      expect(boardFullName('cnise'), 'Nile (CNISE)');
      expect(boardFullName(''), isNull);
      expect(boardMarkAsset('other'), isNull);
    });
  });

  group('profile', () {
    test('what the website keeps that the app lacks', () {
      final p = WebProfile.fromJson({
        'full_name': 'Sara Ahmed',
        'email': 'sara@example.test',
        'phone': '+201000000000',
        'parent_name': 'Ahmed Ali',
        'grade': 10,
        'has_password': false,
        'member_since': '2025-11-03T00:00:00Z',
        'classes': [
          {'_id': 'c1', 'name': 'Group A'},
        ],
      });
      expect(p.parentName, 'Ahmed Ali');
      expect(p.hasPassword, isFalse);
      expect(p.memberSince, DateTime.utc(2025, 11, 3));
      expect(p.classes, [('c1', 'Group A')]);
    });

    test('a refusal comes back with the field it is about', () async {
      final server = _Server()
        ..status = 400
        ..body = {
          'success': false,
          'error': 'That is not your current password.',
          'field': 'password',
        };
      final client = ApiClient(
        tokenStore: _Tokens(),
        onForceLogout: ({String? reason, String? message}) async {},
      );
      client.dio.httpClientAdapter = server;
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);
      await expectLater(
        container
            .read(webProfileRepositoryProvider)
            .changeEmail(email: 'new@example.test', password: 'x'),
        throwsA(
          isA<FieldError>().having((e) => e.field, 'field', 'password').having(
                (e) => e.message,
                'message',
                contains('current password'),
              ),
        ),
      );
      final (method, path, sent) = server.requests.single;
      expect(method, 'POST');
      expect(path, endsWith('/web/profile/email'));
      expect(sent, {'email': 'new@example.test', 'password': 'x'});
    });
  });

  testWidgets('typing the code checks in and shows the result', (tester) async {
    final server = _Server()
      ..body = {
        'success': true,
        'data': {
          'status': 'present',
          'already': false,
          'session_title': 'Lesson 12',
          'class_name': 'Group A',
          'checked_in_at': '2026-12-10T09:05:00Z',
        },
      };
    final client = ApiClient(
      tokenStore: _Tokens(),
      onForceLogout: ({String? reason, String? message}) async {},
    );
    client.dio.httpClientAdapter = server;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AttendScreen(sessionId: 's1'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('Enter the code on screen'), findsOneWidget);
    expect(
      find.text('Lesson 12 · Group A'),
      findsOneWidget,
      reason: 'which lesson',
    );

    await tester.enterText(find.byKey(const Key('attend-code')), 'ab12cd');
    await tester.pump();
    await tester.tap(find.text('Check in'));
    await _settle(tester);

    final post = server.requests.firstWhere((r) => r.$1 == 'POST');
    expect(post.$2, endsWith('/web/attend'));
    expect(post.$3, {'code': 'AB12CD'});
    expect(find.text("You're marked present"), findsOneWidget);
    expect(find.text('Recorded'), findsOneWidget);
  });

  testWidgets('a refused QR link says why and offers the code instead',
      (tester) async {
    final server = _Server()
      ..status = 409
      ..body = {
        'success': false,
        'error':
            'Check-in for that lesson is closed. Ask your teacher to mark you in.',
      };
    final client = ApiClient(
      tokenStore: _Tokens(),
      onForceLogout: ({String? reason, String? message}) async {},
    );
    client.dio.httpClientAdapter = server;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AttendScreen(token: 'tok'),
        ),
      ),
    );
    await _settle(tester);
    final post = server.requests.firstWhere((r) => r.$1 == 'POST');
    expect(post.$2, endsWith('/web/attend/tok'));
    expect(
      find.textContaining('Check-in for that lesson is closed'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('attend-code')), findsOneWidget);
  });
}
