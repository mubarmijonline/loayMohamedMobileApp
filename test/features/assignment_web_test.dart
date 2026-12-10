// Homework and exams through the website's API: the list and detail shapes
// (grade letters, pages done, guest exams, comments, self-marking, marking
// progress, what was handed in), and the hand-in a megabyte at a time.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/env/app_env.dart';
import 'package:loay_mohamed_elearning/core/error/failures.dart';
import 'package:loay_mohamed_elearning/core/network/api_client.dart';
import 'package:loay_mohamed_elearning/core/network/web_api.dart';
import 'package:loay_mohamed_elearning/core/storage/secure_token_store.dart';
import 'package:loay_mohamed_elearning/features/_shared/models.dart';
import 'package:loay_mohamed_elearning/features/assignments/assignment_web.dart';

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

/// Answers by method + path; records every request and body.
class _Server implements HttpClientAdapter {
  _Server(this.answer);
  final (int, Object?) Function(RequestOptions o, List<int> body) answer;
  final requests = <RequestOptions>[];
  final bodies = <List<int>>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    final body = stream == null
        ? <int>[]
        : (await stream.toList()).expand((c) => c).toList();
    requests.add(o);
    bodies.add(body);
    final (status, data) = answer(o, body);
    if (status == 0) {
      throw DioException(
        requestOptions: o,
        type: DioExceptionType.connectionError,
        error: 'dropped',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_Server server) {
  final c = ApiClient(
    tokenStore: _Tokens(),
    onForceLogout: ({String? reason, String? message}) async {},
  );
  c.dio.httpClientAdapter = server;
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => AppEnv.load(Flavor.dev));

  group('website shapes', () {
    test('a list row carries the released mark, grade, pages and guest tag',
        () {
      final a = Assignment.fromJson(const {
        '_id': 'a3',
        'title': 'Exam 3',
        'type': 'quiz',
        'class_id': 'c2',
        'class_name': 'Group B',
        'submission_status': 'graded',
        'submission_states': ['submitted', 'graded'],
        'grade': 82,
        'grade_letter': 'A*',
        'max_score': 100,
        'completion': {'percent': 60, 'pages_done': 3, 'pages_total': 5},
        'guest_of': {'class_id': 'c2', 'class_name': 'Group B'},
      });
      expect(a.visibleGrade, 82);
      expect(a.awaitingRelease, isFalse);
      expect(a.gradeLetter, 'A*');
      expect(a.completion!.pagesDone, 3);
      expect(a.guestOf!.className, 'Group B');
      expect(a.guestOf!.canUpload, isNull);
    });

    test('graded with no released mark is awaiting release, never a zero', () {
      final a = Assignment.fromJson(const {
        '_id': 'a4',
        'title': 'Exam 4',
        'type': 'quiz',
        'submission_status': 'graded',
        'grade': null,
      });
      expect(a.visibleGrade, isNull);
      expect(a.awaitingRelease, isTrue);
    });

    test('the detail extras: comments, self-mark, progress, handed-in parts',
        () {
      final x = AssignmentExtras.fromJson(const {
        'grade_letter': '8',
        'marking_progress': 'awaiting_release',
        'guest_of': {'class_name': 'Group B', 'can_upload': false},
        'self_mark': {'allowed': true, 'status': 'used', 'can_mark': false},
        'comments': [
          {
            'id': 'm1',
            'text': 'Look at Q3 again.',
            'author_name': 'Mr. Loay',
            'author_role': 'Teacher',
            'created_at': '2026-12-01T10:00:00Z',
            'replies': [
              {
                'id': 'r1',
                'text': 'Done',
                'author_name': 'Sara',
                'author_role': 'Student',
                'mine': true,
              },
            ],
          },
        ],
        'submission': {
          'released': false,
          'files': [
            {
              'filename': 'scan.pdf',
              'parts': [
                {'name': 'page1.jpg', 'pages': 1},
                {'name': 'page2.jpg', 'pages': 1},
              ],
            },
            {'filename': 'extra.pdf'},
          ],
        },
      });
      expect(x.gradeLetter, '8');
      expect(x.markingProgress, 'awaiting_release');
      expect(x.guestOf!.canUpload, isFalse);
      expect(x.selfMark!.allowed, isTrue);
      expect(x.selfMark!.canMark, isFalse);
      expect(x.comments.single.replies.single.mine, isTrue);
      expect(
        x.handedIn.map((p) => p.name),
        ['page1.jpg', 'page2.jpg', 'extra.pdf'],
      );
      expect(x.released, isFalse);
    });

    test('extras lay the grade and guest tag over the app API detail', () {
      final base = Assignment.fromJson(const {
        'assignment': {'_id': 'a3', 'title': 'Exam 3', 'type': 'quiz'},
        'submission': {'status': 'graded', 'released': true, 'grade': 70},
      });
      final merged = base.withExtras(
        const AssignmentExtras(
          gradeLetter: 'B',
          guestOf: GuestOf(className: 'Group B', canUpload: true),
        ),
      );
      expect(merged.visibleGrade, 70);
      expect(merged.gradeLetter, 'B');
      expect(merged.guestOf!.canUpload, isTrue);
    });
  });

  group('website calls', () {
    test('a reply goes to the website route and answers every thread',
        () async {
      final server = _Server(
        (o, b) => (
          200,
          {
            'success': true,
            'data': {
              'comments': [
                {
                  'id': 'm1',
                  'text': 'Hi',
                  'author_name': 'T',
                  'author_role': 'Teacher',
                },
              ],
            },
          }
        ),
      );
      final client = _client(server);
      final repo = AssignmentWebRepository(WebApi(client), client);
      final threads = await repo.reply('a1', 'm1', '  Thanks  ');
      expect(
        server.requests.single.path,
        endsWith('/web/assignments/a1/comments/m1/replies'),
      );
      expect(jsonDecode(utf8.decode(server.bodies.single)), {'text': 'Thanks'});
      expect(threads.single.id, 'm1');
    });

    test("the website's own error text reaches the student", () async {
      final server = _Server(
        (o, b) => (
          400,
          {
            'success': false,
            'error': 'This work is already marked, so it cannot change.',
          }
        ),
      );
      final client = _client(server);
      final repo = AssignmentWebRepository(WebApi(client), client);
      await expectLater(
        repo.removeHandedIn('a1', 1),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            'This work is already marked, so it cannot change.',
          ),
        ),
      );
      expect(server.requests.single.method, 'DELETE');
      expect(
        server.requests.single.path,
        endsWith('/web/assignments/a1/submission/files/1'),
      );
    });
  });

  group('hand-in in pieces', () {
    PickedFile file(String name, int size) => PickedFile(
          name: name,
          bytes: Uint8List.fromList(List.generate(size, (i) => i % 251)),
        );

    test('sends each file a piece at a time, then finishes once', () async {
      final held = <int, int>{};
      final server = _Server((o, body) {
        if (o.method == 'POST' && o.path.endsWith('/uploads')) {
          return (
            200,
            {
              'success': true,
              'data': {'upload_id': 'u1', 'chunk_bytes': 4},
            }
          );
        }
        if (o.method == 'PUT') {
          final index = int.parse(o.path.split('/').last);
          final offset = o.queryParameters['offset'] as int;
          held[index] = offset + body.length;
          return (
            200,
            {
              'success': true,
              'data': {'received': held[index], 'resync': false},
            }
          );
        }
        return (
          200,
          {
            'success': true,
            'data': {'updated': true},
          }
        );
      });
      final up = PieceUploader(_client(server), 'a1', chunkBytes: 4);
      final seen = <UploadProgress>[];
      await up.send(
        [file('a.jpg', 10), file('b.pdf', 3)],
        answerText: ' see page 2 ',
        onProgress: seen.add,
      );
      final puts = server.requests.where((r) => r.method == 'PUT').toList();
      expect(puts.map((r) => r.queryParameters['offset']), [0, 4, 8, 0]);
      expect(puts.first.headers['content-type'], 'application/octet-stream');
      expect(held, {0: 10, 1: 3});
      final start = jsonDecode(utf8.decode(server.bodies.first)) as Map;
      expect((start['files'] as List).map((f) => f['size']), [10, 3]);
      final finish = server.requests.last;
      expect(finish.path, endsWith('/uploads/u1/finish'));
      expect(
        jsonDecode(utf8.decode(server.bodies.last)),
        {'text_content': 'see page 2'},
      );
      expect(seen.last.saving, isTrue);
      expect(seen.where((p) => !p.saving).last.sent, 13);

      // Adding to what was handed in says so to the server; replacing does not.
      await up.send([file('c.pdf', 3)], add: true);
      expect(
        jsonDecode(utf8.decode(server.bodies.last)),
        {'text_content': '', 'mode': 'add'},
      );
    });

    test('a 409 says where to carry on; a dropped piece is sent again',
        () async {
      var dropped = false;
      final server = _Server((o, body) {
        if (o.method == 'POST' && o.path.endsWith('/uploads')) {
          return (
            200,
            {
              'success': true,
              'data': {'upload_id': 'u1'},
            }
          );
        }
        if (o.method == 'PUT') {
          final offset = o.queryParameters['offset'] as int;
          if (offset == 0) {
            // The server already holds the first 6 bytes.
            return (
              409,
              {
                'success': true,
                'data': {'received': 6, 'resync': true},
              }
            );
          }
          if (!dropped) {
            dropped = true;
            return (0, null);
          }
          return (
            200,
            {
              'success': true,
              'data': {'received': offset + body.length},
            }
          );
        }
        return (
          200,
          {
            'success': true,
            'data': {'updated': true},
          }
        );
      });
      final up = PieceUploader(_client(server), 'a1', chunkBytes: 4)
        ..wait = (_) async {};
      await up.send([file('a.jpg', 9)]);
      final offsets = server.requests
          .where((r) => r.method == 'PUT')
          .map((r) => r.queryParameters['offset'])
          .toList();
      expect(offsets, [0, 6, 6]);
      expect(server.requests.last.path, endsWith('/finish'));
    });

    test('a refusal is final and saves nothing', () async {
      final server = _Server((o, body) {
        if (o.method == 'POST' && o.path.endsWith('/uploads')) {
          return (
            200,
            {
              'success': true,
              'data': {'upload_id': 'u1'},
            }
          );
        }
        return (
          400,
          {
            'success': false,
            'error': {'code': 'invalid_upload', 'message': 'Too big'},
          }
        );
      });
      final up = PieceUploader(_client(server), 'a1', chunkBytes: 4)
        ..wait = (_) async {};
      await expectLater(
        up.send([file('a.jpg', 9)]),
        throwsA(isA<ValidationFailure>()),
      );
      expect(server.requests.where((r) => r.method == 'PUT').length, 1);
      expect(server.requests.any((r) => r.path.endsWith('/finish')), isFalse);
    });

    test('nothing to send is refused before any request', () async {
      final server = _Server((o, b) => (200, {}));
      final up = PieceUploader(_client(server), 'a1');
      await expectLater(up.send(const []), throwsA(isA<ValidationFailure>()));
      expect(server.requests, isEmpty);
    });
  });
}
