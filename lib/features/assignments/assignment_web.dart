import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env/app_env.dart';
import '../../core/error/error_mapper.dart';
import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../../core/network/web_api.dart';
import '../../core/providers.dart';
import '../_shared/models.dart';

/// Homework and exams through the website's own API (`/api/v1/web/`), for
/// what only it carries: grade letters, pages done, guest exams, comments,
/// marking progress, self-marking and taking one file out of a hand-in.
/// Website: `student_v2/api.py`, `pages/AssignmentDetail.tsx`.
class AssignmentWebRepository {
  AssignmentWebRepository(this._web, this._client);
  final WebApi _web;
  final ApiClient _client;

  /// The website's list, with grade letters, pages done and guest exams.
  Future<List<Assignment>> list({String? type}) => _web.get(
        'assignments',
        (d) => (d as List? ?? const [])
            .whereType<Map>()
            .map((m) => Assignment.fromJson(Map<String, dynamic>.from(m)))
            .toList(),
        query: {if (type != null) 'type': type},
      );

  Future<AssignmentExtras> extras(String id) => _web.get(
        'assignments/$id',
        (d) => AssignmentExtras.fromJson(
          Map<String, dynamic>.from(d as Map? ?? const {}),
        ),
      );

  List<AssignmentComment> _threads(Object? d) =>
      AssignmentComment.listFrom((d as Map?)?['comments']);

  /// Reply under a comment the team wrote; answers with every thread.
  Future<List<AssignmentComment>> reply(
    String id,
    String commentId,
    String text,
  ) =>
      _web.post(
        'assignments/$id/comments/$commentId/replies',
        body: {'text': text.trim()},
        parse: _threads,
      );

  /// Delete one of the student's own replies; answers with every thread.
  Future<List<AssignmentComment>> deleteReply(String id, String replyId) async {
    try {
      final res = await _client.dio
          .delete<dynamic>(_web.path('assignments/$id/comments/$replyId'));
      final body = res.data;
      return _threads(body is Map ? body['data'] : null);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// Take one file out of what was handed in; the others stay.
  Future<void> removeHandedIn(String id, int index) =>
      _web.delete('assignments/$id/submission/files/$index');

  /// Mark this paper now against the mark scheme. Takes about a minute.
  /// Returns the message to show when the mark is held for the teacher.
  Future<String?> selfMark(String id) async {
    try {
      final res = await _client.dio.post<dynamic>(
        _web.path('assignments/$id/self-mark'),
        data: const {},
        options: Options(receiveTimeout: const Duration(minutes: 4)),
      );
      final data = res.data is Map ? (res.data as Map)['data'] : null;
      if (data is Map && data['held'] == true) {
        return (data['message'] ??
                'Your teacher will check it before you see the mark.')
            .toString();
      }
      return null;
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// Ask the teacher for another go at marking.
  Future<void> requestSelfMark(String id, String reason) => _web.post(
        'assignments/$id/self-mark/request',
        body: {'reason': reason},
        parse: (_) {},
      );

  /// A hand-in sent a megabyte at a time, as the website does
  /// ([PieceUploader]); through the app API's own upload routes.
  PieceUploader uploader(String id) => PieceUploader(_client, id);
}

final assignmentWebProvider = Provider<AssignmentWebRepository>(
  (ref) => AssignmentWebRepository(
    ref.read(webApiProvider),
    ref.read(apiClientProvider),
  ),
);

/// One file picked for handing in.
class PickedFile {
  const PickedFile({required this.name, required this.bytes, this.mime});
  final String name;
  final Uint8List bytes;
  final String? mime;
  int get size => bytes.length;
}

/// How far a hand-in has got: bytes the server confirmed of the total.
class UploadProgress {
  const UploadProgress(this.sent, this.total, {this.saving = false});
  final int sent;
  final int total;

  /// Every byte is in; the server is checking and saving.
  final bool saving;
  double get fraction => total == 0 ? 0 : (sent / total).clamp(0, 1);
}

/// Hand in work a megabyte at a time, carrying on after a dropped connection
/// (website `uploadSubmissionInPieces`; server `services/resumable_upload.py`,
/// app routes `/student/assignments/<id>/uploads...`).
///
/// Each piece is confirmed by the server; a dropped piece is sent again from
/// what the server says it holds (a 409 answer is "carry on from here", not a
/// failure). Nothing changes the student's submission until every byte is in
/// and `finish` has saved the new one: replacing what was handed in, or
/// added after it with `add` (website: "Add to what I handed in").
class PieceUploader {
  PieceUploader(this._client, this.assignmentId, {this.chunkBytes = 1 << 20});

  final ApiClient _client;
  final String assignmentId;
  final int chunkBytes;

  /// Tries per piece before giving up, waiting longer each time.
  static const pieceTries = 6;

  /// Overridable in tests.
  Future<void> Function(Duration) wait = Future<void>.delayed;

  String get _base =>
      '${AppEnv.I.apiV1Prefix}/student/assignments/$assignmentId/uploads';

  Map<String, dynamic> _data(Response<dynamic> res) {
    final body = res.data;
    final d = body is Map ? body['data'] : null;
    return d is Map ? Map<String, dynamic>.from(d) : const {};
  }

  Future<void> send(
    List<PickedFile> files, {
    String answerText = '',
    bool add = false,
    void Function(UploadProgress)? onProgress,
  }) async {
    if (files.isEmpty) {
      throw const ValidationFailure(
        'Add a file before submitting.',
        code: 'empty_submission',
      );
    }
    final total = files.fold<int>(0, (n, f) => n + f.size);
    final Response<dynamic> opened;
    try {
      opened = await _client.dio.post<dynamic>(
        _base,
        data: {
          'files': [
            for (final f in files)
              {
                'name': f.name,
                'size': f.size,
                'type': f.mime ?? 'application/octet-stream',
              },
          ],
        },
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
    final uploadId = _data(opened)['upload_id']?.toString();
    if (uploadId == null || uploadId.isEmpty) {
      throw const ServerFailure('The upload could not be started.');
    }

    final received = List<int>.filled(files.length, 0);
    int confirmed() => received.fold(0, (n, b) => n + b);

    for (var index = 0; index < files.length; index++) {
      final file = files[index];
      var offset = 0;
      var failures = 0;
      while (offset < file.size) {
        final end = (offset + chunkBytes).clamp(0, file.size);
        final piece = file.bytes.sublist(offset, end);
        try {
          final res = await _client.dio.put<dynamic>(
            '$_base/$uploadId/files/$index',
            queryParameters: {'offset': offset},
            // Bytes, not a stream: the auth interceptor may replay the
            // request after refreshing the token, and a stream reads once.
            data: piece,
            options: Options(
              contentType: 'application/octet-stream',
              // 409 is the server saying where to carry on from.
              validateStatus: (s) =>
                  s != null && ((s >= 200 && s < 300) || s == 409),
            ),
          );
          final at = int.tryParse('${_data(res)['received']}') ?? offset;
          offset = at;
          received[index] = at;
          failures = 0;
          onProgress?.call(UploadProgress(confirmed(), total));
        } on DioException catch (e) {
          // A refusal is final; a dropped connection is tried again.
          final status = e.response?.statusCode;
          if (status != null && status >= 400 && status < 500) {
            throw ErrorMapper.fromDio(e);
          }
          failures++;
          if (failures >= pieceTries) throw ErrorMapper.fromDio(e);
          await wait(
            Duration(
              milliseconds: (1000 * (1 << (failures - 1))).clamp(0, 15000),
            ),
          );
        }
      }
    }

    // Every byte is there; only this request changes what the teacher sees.
    onProgress?.call(UploadProgress(total, total, saving: true));
    for (var attempt = 1;; attempt++) {
      try {
        await _client.dio.post<dynamic>(
          '$_base/$uploadId/finish',
          data: {
            'text_content': answerText.trim(),
            // After what was handed in, not instead of it (website "add").
            if (add) 'mode': 'add',
          },
        );
        return;
      } on DioException catch (e) {
        // An earlier finish still saving, or a dropped answer: ask again.
        final code = _code(e);
        final retry = e.response == null || code == 'saving';
        if (!retry || attempt >= 8) throw ErrorMapper.fromDio(e);
        await wait(Duration(seconds: 2 * attempt.clamp(1, 4)));
      }
    }
  }

  static String? _code(DioException e) {
    final body = e.response?.data;
    final err = body is Map ? body['error'] : null;
    return err is Map ? err['code']?.toString() : null;
  }
}
