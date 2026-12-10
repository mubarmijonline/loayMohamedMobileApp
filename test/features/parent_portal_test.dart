// The parent side reads the website's parent portal (/api/parent/...)
// through the app's /api/v1/web/ bridge: these pin the shapes it parses and
// the requests it makes.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/env/app_env.dart';
import 'package:loay_mohamed_elearning/core/network/api_client.dart';
import 'package:loay_mohamed_elearning/core/network/web_api.dart';
import 'package:loay_mohamed_elearning/core/storage/secure_token_store.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/models.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/repository.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.data);
  Object? data;
  final requests = <RequestOptions>[];
  final bodies = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    bodies.add(o.data);
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => AppEnv.load(Flavor.dev));

  test('me: the parent, the details still missing, each child', () {
    final me = ParentMe.fromJson({
      'parent': {
        'id': 'p1',
        'name': 'Ahmed Ali',
        'phone': '01000000001',
        'email': '',
        'relation': null,
      },
      'missing': ['relation'],
      'children': [
        {
          'id': 'u1',
          'name': 'Sara Ahmed',
          'first_name': 'Sara',
          'course_line': 'IGCSE Maths',
          'classes': [
            {'id': 'c1', 'name': 'Group A', 'course_line': 'IGCSE'},
          ],
          'contacts': [
            {
              'id': 'a1',
              'name': 'Mona',
              'phone': '+201000000009',
              'class_id': 'c1',
              'class_name': 'Group A',
            },
          ],
        },
      ],
    });
    expect(me.relation, isNull);
    expect(me.missing, ['relation']);
    expect(me.children.single.firstName, 'Sara');
    expect(me.children.single.classes.single.courseLine, 'IGCSE');
    expect(me.children.single.contacts.single.phone, '+201000000009');
  });

  test('an exam: score, states, note, comparison, marking, comments', () {
    final d = WorkDetail.fromJson({
      'id': 'a3',
      'title': 'Exam 3',
      'kind': 'exam',
      'class_name': 'Group A',
      'guest_of': null,
      'due_at': '2026-11-30T09:00:00Z',
      'submitted_at': '2026-11-29T18:00:00Z',
      'states': ['submitted', 'graded'],
      'score': {'grade': 17, 'max': 20, 'percent': 85},
      'has_sheet': false,
      'completion': null,
      'value': 85,
      'note_preview': 'Good',
      'description': '',
      'released': true,
      'parent_note': 'Strong paper.',
      'feedback': '',
      'paper_url': '/api/parent/children/u1/assignments/a3/paper.pdf',
      'sheet_url': null,
      'marking': {
        'parts': [
          {
            'label': 'Q1',
            'topic': 'Number',
            'max': 4,
            'awarded': 3,
            'comment': '',
          },
        ],
        'strengths': ['Algebra'],
        'priorities': ['Circles'],
        'target': 'Grade 9',
      },
      'comments': [
        {
          'id': 'm1',
          'text': 'Well done',
          'author_name': 'Mr. Loay',
          'created_at': '2026-12-01T10:00:00Z',
          'replies': [
            {'id': 'm2', 'text': 'Thanks', 'author_name': 'Sara'},
          ],
        },
      ],
      'comparison': {
        'average': 71.5,
        'rank': {'position': 3, 'of': 24},
        'highest': 97,
        'spread': {
          'bands': [0, 0, 1, 2, 3, 5, 6, 4, 2, 1],
          'child_band': 8,
        },
      },
    });
    expect(d.row.isExam, isTrue);
    expect(d.row.percent, 85);
    expect(d.row.score!.max, 20);
    expect(d.row.states, contains('graded'));
    expect(d.parentNote, 'Strong paper.');
    expect(d.paperUrl, endsWith('paper.pdf'));
    expect(d.marking!.parts.single.awarded, 3);
    expect(d.comments.single.replies.single.authorName, 'Sara');
    expect(d.comparison!.rankPosition, 3);
    expect(d.comparison!.bands.length, 10);
    expect(d.comparison!.childBand, 8);
  });

  test('a missing maximum stays missing, not 100', () {
    final r = WorkRow.fromJson({
      'id': 'a',
      'title': 'T',
      'kind': 'homework',
      'states': ['graded'],
      'score': {'grade': 17, 'max': null, 'percent': null},
    });
    expect(r.score!.max, isNull);
    expect(r.percent, isNull);
  });

  test('summary, learning, attendance and absences', () {
    final s = Summary.fromJson({
      'exams': {'average': 78, 'marked': 2, 'best': 82},
      'homework': {'handed_in': 9, 'due': 12, 'average': 70, 'marked': 5},
      'attendance': {
        'rate': 92,
        'counts': {'present': 11, 'absent': 1},
        'total': 12,
        'online_this_week': {
          'attended': 1,
          'per_week': 2,
          'label': 'This week',
        },
      },
      'lessons': {'watched': 15, 'total': 24},
      'exam_trend': [
        {'id': 'a4', 'title': 'Exam 2', 'percent': 74},
        {'id': 'a3', 'title': 'Exam 3', 'percent': 82},
      ],
      'latest_exam': {
        'id': 'a3',
        'title': 'Exam 3',
        'kind': 'exam',
        'states': ['graded'],
        'parent_note': 'Note',
      },
      'coming_up': [],
      'missed_streak': {
        'count': 3,
        'class_name': 'Group A',
        'missed': [
          {'title': 'HW 4', 'due_at': '2026-11-01T00:00:00Z'},
        ],
      },
    });
    expect(s.examsAverage, 78);
    expect(s.attendanceCounts['absent'], 1);
    expect(s.onlineThisWeek!.perWeek, 2);
    expect(s.examTrend.last.percent, 82);
    expect(s.latestExam!.parentNote, 'Note');
    expect(s.missedStreak!.missed.single.$1, 'HW 4');

    final l = Learning.fromJson({
      'lessons': [
        {'id': 'v1', 'title': 'Circles', 'percent': 46, 'watched': false},
      ],
      'past_papers': [],
      'session_pdfs': [
        {'id': 'p1', 'title': 'Notes', 'file_url': '/api/parent/x/file'},
      ],
      'sheets': [
        {'id': 's1', 'title': 'HW 7', 'due_at': '2026-12-12', 'file_url': '/s'},
      ],
    });
    expect(l.lessons.single.percent, 46);
    expect(l.sessionPdfs.single.fileUrl, '/api/parent/x/file');
    expect(l.sheets.single.at, isNotNull);

    final a = Attendance.fromJson({
      'sessions': [
        {'id': 's', 'date': '2026-12-01T16:00:00Z', 'status': 'late'},
      ],
      'counts': {'late': 1},
      'rate': 100,
      'online': [
        {'label': 'Week 1', 'attended': 2, 'per_week': 2},
      ],
    });
    expect(a.sessions.single.status, 'late');
    expect(a.online.single.attended, 2);

    final ab = Absences.fromJson({
      'requests': [
        {
          'id': 'r',
          'class_name': 'Group A',
          'dates': ['2026-12-10'],
          'reason': 'illness',
          'status': 'declined',
          'decline_reason': 'No note',
        },
      ],
      'classes': [
        {'id': 'c1', 'name': 'Group A'},
      ],
      'min_date': '2026-12-03',
      'max_date': null,
    });
    expect(ab.requests.single.status, 'declined');
    expect(ab.classes.single.$1, 'c1');
    expect(ab.minDate.day, 3);
  });

  group('requests', () {
    late _Adapter adapter;
    late ParentPortalRepository repo;

    setUp(() {
      final client = ApiClient(
        tokenStore: _Tokens(),
        onForceLogout: ({String? reason, String? message}) async {},
      );
      adapter = _Adapter(const <String, dynamic>{});
      client.dio.httpClientAdapter = adapter;
      repo = ParentPortalRepository(WebApi(client));
    });

    test('the website path, and the course when one is chosen', () async {
      await repo.summary('u1', 'c2');
      final r = adapter.requests.single;
      expect(r.path, endsWith('/api/v1/web/children/u1/summary'));
      expect(r.queryParameters, {'class_id': 'c2'});

      adapter.data = <Object?>[];
      await repo.work('u1', null);
      expect(
        adapter.requests.last.path,
        endsWith('/web/children/u1/assignments'),
      );
      expect(adapter.requests.last.queryParameters, isEmpty);
    });

    test('an absence goes as the website form: fields, repeated dates',
        () async {
      await repo.reportAbsence(
        'u1',
        classId: 'c1',
        dates: ['2026-12-10', '2026-12-11'],
        reason: 'illness',
        note: 'Fever',
      );
      final r = adapter.requests.single;
      expect(r.method, 'POST');
      expect(r.path, endsWith('/web/children/u1/absences'));
      final form = adapter.bodies.single! as FormData;
      expect(
        form.fields.where((f) => f.key == 'dates').map((f) => f.value),
        ['2026-12-10', '2026-12-11'],
      );
      expect(form.fields.firstWhere((f) => f.key == 'class_id').value, 'c1');
    });

    test('password and phone go to the website routes', () async {
      adapter.data = null;
      await repo.changePassword(currentPassword: 'a', newPassword: 'bbbbbb');
      expect(adapter.requests.last.path, endsWith('/web/password'));
      adapter.data = {
        'parent': {'id': 'p', 'name': 'A', 'phone': '0100'},
        'missing': [],
        'children': [],
      };
      final me = await repo.changePhone(phone: '0100', currentPassword: 'a');
      expect(adapter.requests.last.path, endsWith('/web/phone'));
      expect(me.phone, '0100');
    });

    test('a report the website makes on opening', () {
      expect(
        repo.reportUrl('u1', 'full'),
        '/api/parent/children/u1/report/full.pdf',
      );
    });
  });
}
