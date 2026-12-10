import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/web_api.dart';

/// Attendance check-in, as the website's (`Attend.tsx`, server
/// `student_v2/api.py` `checkins/open` and `attend`; milestone 12 in
/// loay_mohamed).
///
/// A lesson takes attendance while the teacher's QR screen is up. The
/// student checks in by opening the QR's link (a token) or by typing the
/// six-character code shown under it. Nothing here marks anyone without that
/// code: the open list only decides whether to offer a check-in.

/// A lesson taking attendance right now, in one of the student's courses.
class OpenCheckin {
  const OpenCheckin({
    required this.sessionId,
    required this.classId,
    required this.className,
    required this.title,
    required this.checkedIn,
    this.openedAt,
  });

  final String sessionId;
  final String classId;
  final String className;
  final String title;

  /// Already present or late for it.
  final bool checkedIn;
  final DateTime? openedAt;

  factory OpenCheckin.fromJson(Map<String, dynamic> j) => OpenCheckin(
        sessionId: (j['session_id'] ?? '').toString(),
        classId: (j['class_id'] ?? '').toString(),
        className: (j['class_name'] ?? '').toString(),
        title: (j['title'] ?? '').toString().trim().isEmpty
            ? 'Session'
            : j['title'].toString(),
        checkedIn: j['checked_in'] == true,
        openedAt: DateTime.tryParse((j['opened_at'] ?? '').toString()),
      );

  static List<OpenCheckin> listFrom(Object? data) => [
        if (data is List)
          for (final row in data)
            if (row is Map)
              OpenCheckin.fromJson(Map<String, dynamic>.from(row)),
      ];
}

/// What a check-in recorded.
class CheckinResult {
  const CheckinResult({
    required this.status,
    required this.already,
    required this.sessionTitle,
    required this.className,
    this.checkedInAt,
  });

  /// `present` or `late`.
  final String status;

  /// Scanning twice is one record: true when it was already recorded.
  final bool already;
  final String sessionTitle;
  final String className;
  final DateTime? checkedInAt;

  bool get isLate => status == 'late';

  factory CheckinResult.fromJson(Map<String, dynamic> j) => CheckinResult(
        status: (j['status'] ?? 'present').toString(),
        already: j['already'] == true,
        sessionTitle: (j['session_title'] ?? 'Session').toString(),
        className: (j['class_name'] ?? '').toString(),
        checkedInAt: DateTime.tryParse((j['checked_in_at'] ?? '').toString()),
      );
}

/// The six characters a typed code may hold, upper-cased.
String normaliseCheckinCode(String raw) {
  final kept = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return kept.length > 6 ? kept.substring(0, 6) : kept;
}

/// The token from the QR's link, whatever form it arrives in: a bare token,
/// `/student/app/attend/<token>`, or the full website address.
String? checkinTokenFrom(String linkOrToken) {
  final s = linkOrToken.trim();
  if (s.isEmpty) return null;
  final m = RegExp(r'/attend/([^/?#\s]+)').firstMatch(s);
  if (m != null) return Uri.decodeComponent(m.group(1)!);
  if (s.contains('/') || s.contains(' ')) return null;
  return s;
}

class CheckinRepository {
  CheckinRepository(this._web);
  final WebApi _web;

  Future<List<OpenCheckin>> open() =>
      _web.get('/checkins/open', OpenCheckin.listFrom);

  /// Checks in with the QR link's token.
  Future<CheckinResult> withToken(String token) => _web.post(
        '/attend/${Uri.encodeComponent(token)}',
        parse: (d) =>
            CheckinResult.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  /// Checks in with the code typed from the teacher's screen.
  Future<CheckinResult> withCode(String code) => _web.post(
        '/attend',
        body: {'code': normaliseCheckinCode(code)},
        parse: (d) =>
            CheckinResult.fromJson(Map<String, dynamic>.from(d as Map)),
      );
}

final checkinRepositoryProvider = Provider<CheckinRepository>(
  (ref) => CheckinRepository(ref.read(webApiProvider)),
);

/// Lessons taking attendance now. Refreshed by whoever shows it (the banner
/// asks again every 30 seconds, as the website's class page does).
final openCheckinsProvider = FutureProvider.autoDispose<List<OpenCheckin>>(
  (ref) => ref.read(checkinRepositoryProvider).open(),
);
