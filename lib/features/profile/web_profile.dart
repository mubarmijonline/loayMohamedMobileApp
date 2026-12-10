import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/web_api.dart';
import '../../core/providers.dart';

/// The student's profile as the website keeps it (`/api/student/profile`):
/// what the app's own profile lacks, such as the parent's name, the courses,
/// when they joined, and whether a password is set.
class WebProfile {
  const WebProfile({
    required this.fullName,
    required this.email,
    required this.phone,
    this.parentName = '',
    this.parentPhone = '',
    this.school = '',
    this.grade,
    this.hasPassword = true,
    this.memberSince,
    this.classes = const [],
  });

  final String fullName;
  final String email;
  final String phone;
  final String parentName;
  final String parentPhone;
  final String school;
  final int? grade;

  /// An account made with Google has none until the student sets one.
  final bool hasPassword;
  final DateTime? memberSince;

  /// The student's courses: (id, name).
  final List<(String, String)> classes;

  factory WebProfile.fromJson(Map<String, dynamic> j) => WebProfile(
        fullName: (j['full_name'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        parentName: (j['parent_name'] ?? '').toString(),
        parentPhone: (j['parent_phone'] ?? '').toString(),
        school: (j['school'] ?? '').toString(),
        grade: j['grade'] is num
            ? (j['grade'] as num).toInt()
            : int.tryParse('${j['grade'] ?? ''}'),
        hasPassword: j['has_password'] != false,
        memberSince: DateTime.tryParse((j['member_since'] ?? '').toString()),
        classes: [
          if (j['classes'] is List)
            for (final c in j['classes'] as List)
              if (c is Map)
                ((c['_id'] ?? '').toString(), (c['name'] ?? '').toString()),
        ],
      );
}

/// A refusal tied to one field, as the website reports it
/// (`{error: "...", field: "email"}`), so the message goes under that input.
class FieldError implements Exception {
  const FieldError(this.message, [this.field]);
  final String message;
  final String? field;

  @override
  String toString() => message;
}

class WebProfileRepository {
  WebProfileRepository(this._web, this._dio);
  final WebApi _web;
  final Dio _dio;

  Future<WebProfile> load() => _web.get(
        '/profile',
        (d) => WebProfile.fromJson(Map<String, dynamic>.from(d as Map)),
      );

  /// The website's email change: the new address and the current password.
  Future<WebProfile> changeEmail({
    required String email,
    required String password,
  }) =>
      _post('/profile/email', {'email': email.trim(), 'password': password});

  Future<WebProfile> _post(String path, Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<dynamic>(_web.path(path), data: body);
      final data = res.data;
      if (data is Map && data['success'] == true && data['data'] is Map) {
        return WebProfile.fromJson(
          Map<String, dynamic>.from(data['data'] as Map),
        );
      }
      throw FieldError(_message(data));
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['error'] != null) {
        throw FieldError(_message(data), data['field']?.toString());
      }
      if (e.type == DioExceptionType.badResponse) {
        throw const FieldError('That did not save. Try again.');
      }
      throw const FieldError('Cannot reach the server. Check your connection.');
    }
  }

  static String _message(Object? data) {
    if (data is Map) {
      final m = data['message'] ?? data['error'];
      if (m is String && m.isNotEmpty) return m;
    }
    return 'That did not save. Try again.';
  }
}

final webProfileRepositoryProvider = Provider<WebProfileRepository>(
  (ref) => WebProfileRepository(
    ref.read(webApiProvider),
    ref.read(apiClientProvider).dio,
  ),
);

final webProfileProvider = FutureProvider.autoDispose<WebProfile>(
  (ref) => ref.read(webProfileRepositoryProvider).load(),
);
