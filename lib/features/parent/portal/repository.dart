import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/web_api.dart';
import 'models.dart';

/// The website's parent portal API (`/api/parent/...`), through the app's
/// bridge. Every rule (which child, which course, what is published) is the
/// website's own.
class ParentPortalRepository {
  ParentPortalRepository(this._web);
  final WebApi _web;

  static Map<String, dynamic>? _course(String? classId) =>
      classId == null ? null : {'class_id': classId};

  static Map<String, dynamic> _m(Object? d) =>
      d is Map ? Map<String, dynamic>.from(d) : const {};
  static List<Map<String, dynamic>> _l(Object? d) => d is List
      ? [
          for (final e in d)
            if (e is Map) Map<String, dynamic>.from(e),
        ]
      : const [];

  Future<ParentMe> me() => _web.get('me', (d) => ParentMe.fromJson(_m(d)));

  /// Name, relation, email. The website refuses what it does not accept,
  /// with the field it is about.
  Future<ParentMe> updateDetails({
    required String name,
    String? relation,
    required String email,
  }) =>
      _web.patch(
        'me',
        body: {
          'name': name,
          if (relation != null) 'relation': relation,
          'email': email,
        },
        parse: (d) => ParentMe.fromJson(_m(d)),
      );

  Future<ParentMe> changePhone({
    required String phone,
    required String currentPassword,
  }) =>
      _web.post(
        'phone',
        body: {'phone': phone, 'current_password': currentPassword},
        parse: (d) => ParentMe.fromJson(_m(d)),
      );

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      _web.post<Object?>(
        'password',
        body: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
        parse: (d) => d,
      );

  Future<Summary> summary(String childId, String? classId) => _web.get(
        'children/$childId/summary',
        (d) => Summary.fromJson(_m(d)),
        query: _course(classId),
      );

  Future<List<WorkRow>> work(String childId, String? classId) => _web.get(
        'children/$childId/assignments',
        (d) => [for (final r in _l(d)) WorkRow.fromJson(r)],
        query: _course(classId),
      );

  Future<WorkDetail> workDetail(String childId, String id) => _web.get(
        'children/$childId/assignments/$id',
        (d) => WorkDetail.fromJson(_m(d)),
      );

  Future<Learning> learning(String childId, String? classId) => _web.get(
        'children/$childId/learning',
        (d) => Learning.fromJson(_m(d)),
        query: _course(classId),
      );

  Future<Attendance> attendance(String childId, String? classId) => _web.get(
        'children/$childId/attendance',
        (d) => Attendance.fromJson(_m(d)),
        query: _course(classId),
      );

  Future<Absences> absences(String childId) => _web.get(
        'children/$childId/absences',
        (d) => Absences.fromJson(_m(d)),
      );

  /// Report an absence, as the website's form does (multipart, with an
  /// optional photo such as a doctor's note).
  Future<void> reportAbsence(
    String childId, {
    required String classId,
    required List<String> dates,
    required String reason,
    String note = '',
    File? photo,
  }) async {
    final form = FormData();
    form.fields
      ..add(MapEntry('class_id', classId))
      ..addAll([for (final d in dates) MapEntry('dates', d)])
      ..add(MapEntry('reason', reason))
      ..add(MapEntry('note', note));
    if (photo != null) {
      form.files.add(
        MapEntry(
          'photo',
          await MultipartFile.fromFile(
            photo.path,
            filename: photo.uri.pathSegments.last,
          ),
        ),
      );
    }
    await _web.post<Object?>(
      'children/$childId/absences',
      body: form,
      parse: (d) => d,
    );
  }

  Future<List<Notice>> notices(String childId) => _web.get(
        'children/$childId/notifications',
        (d) => [for (final n in _l(d)) Notice.fromJson(n)],
      );

  /// A report the website makes on opening it: full, assignments, exams or
  /// attendance.
  String reportUrl(String childId, String kind) =>
      '/api/parent/children/$childId/report/$kind.pdf';

  /// A PDF or picture the website serves, by the URL it gave.
  Future<Uint8List> file(String url, {String? classId}) {
    final u = Uri.parse(url);
    return _web.bytes(
      u.path,
      query: {...u.queryParameters, ...?_course(classId)},
    );
  }
}

final parentPortalProvider = Provider<ParentPortalRepository>(
  (ref) => ParentPortalRepository(ref.read(webApiProvider)),
);

/// (child id, class id or null for all courses).
typedef ChildView = (String, String?);

final parentMeProvider = FutureProvider.autoDispose<ParentMe>(
  (ref) => ref.read(parentPortalProvider).me(),
);

final parentSummaryProvider =
    FutureProvider.autoDispose.family<Summary, ChildView>(
  (ref, v) => ref.read(parentPortalProvider).summary(v.$1, v.$2),
);

final parentWorkProvider =
    FutureProvider.autoDispose.family<List<WorkRow>, ChildView>(
  (ref, v) => ref.read(parentPortalProvider).work(v.$1, v.$2),
);

final parentWorkDetailProvider =
    FutureProvider.autoDispose.family<WorkDetail, (String, String)>(
  (ref, v) => ref.read(parentPortalProvider).workDetail(v.$1, v.$2),
);

final parentLearningProvider =
    FutureProvider.autoDispose.family<Learning, ChildView>(
  (ref, v) => ref.read(parentPortalProvider).learning(v.$1, v.$2),
);

final parentAttendanceProvider =
    FutureProvider.autoDispose.family<Attendance, ChildView>(
  (ref, v) => ref.read(parentPortalProvider).attendance(v.$1, v.$2),
);

final parentAbsencesProvider =
    FutureProvider.autoDispose.family<Absences, String>(
  (ref, id) => ref.read(parentPortalProvider).absences(id),
);

final parentNoticesProvider =
    FutureProvider.autoDispose.family<List<Notice>, String>(
  (ref, id) => ref.read(parentPortalProvider).notices(id),
);

/// Thumbnails (lessons, session PDFs), fetched with the token.
final parentThumbProvider =
    FutureProvider.autoDispose.family<Uint8List?, String>((ref, url) async {
  try {
    return await ref.read(parentPortalProvider).file(url);
  } on Object {
    return null;
  }
});
