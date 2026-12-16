import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/env/app_env.dart';
import '../../../core/error/error_mapper.dart';
import '../../../core/error/failures.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_envelope.dart';
import '../../../core/storage/secure_token_store.dart';
import '../domain/student_user.dart';

class AuthRepository {
  AuthRepository(this._client, this._tokens);

  final ApiClient _client;
  final SecureTokenStore _tokens;

  String get _v1 => AppEnv.I.apiV1Prefix;

  /// Email or phone and password. A [CodeSent] when the server asks for the
  /// WhatsApp code first (services/login_codes, switched on per role).
  Future<SignInStep> login({
    required String identifier,
    required String password,
    String? deviceId,
  }) =>
      _passwordSignIn(
        '$_v1/auth/login',
        {
          'identifier': identifier,
          'password': password,
          if (deviceId != null) 'device_id': deviceId,
        },
        parent: false,
      );

  /// A parent's phone and the password the website gave them.
  Future<SignInStep> parentLogin({
    required String phone,
    required String password,
  }) =>
      _passwordSignIn(
        '$_v1/auth/parent/login',
        {'phone': phone, 'password': password},
        parent: true,
      );

  Future<SignInStep> _passwordSignIn(
    String path,
    Map<String, dynamic> body, {
    required bool parent,
  }) async {
    try {
      final res = await _client.dio.post<dynamic>(
        path,
        data: body,
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(env.errorMessage ?? 'Invalid credentials');
      }
      final data = env.data!;
      if (data['verify_required'] == true) {
        return CodeSent(LoginChallenge.fromJson(data));
      }
      return SignedIn(await _session(data, parent: parent));
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// Saves the session in [data] and returns its user, refusing the wrong
  /// kind of account for the tab it came from.
  Future<StudentUser> _session(
    Map<String, dynamic> data, {
    required bool parent,
  }) async {
    final bundle = TokenBundle.fromAuthPayload(data);
    if (bundle == null) {
      throw const ServerFailure('Auth response missing tokens.');
    }
    await _tokens.save(bundle);
    final userJson = (data['user'] ?? data['student']) as Map?;
    final user = userJson == null
        ? await me()
        : StudentUser.fromJson({
            ...Map<String, dynamic>.from(userJson),
            if (data['linked_students'] != null)
              'linked_students': data['linked_students'],
          });
    if (parent ? !user.isParent : !user.isStudent) {
      await _tokens.clear();
      throw RoleFailure(
        parent
            ? 'This account is not a parent account.'
            : 'This is not a student account. Parents sign in on the Parent tab.',
      );
    }
    return user;
  }

  /// The WhatsApp code after a password: the session.
  Future<StudentUser> verifyLoginCode({
    required String challenge,
    required String code,
    required bool parent,
  }) async {
    try {
      final res = await _client.dio.post<dynamic>(
        '$_v1/auth/login/verify',
        data: {'challenge': challenge, 'code': code},
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(env.errorMessage ?? 'Invalid code');
      }
      return await _session(env.data!, parent: parent);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<LoginChallenge> resendLoginCode(String challenge) async {
    try {
      final res = await _client.dio.post<dynamic>(
        '$_v1/auth/login/resend',
        data: {'challenge': challenge},
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(env.errorMessage ?? 'Could not send a code');
      }
      return LoginChallenge.fromJson(env.data!);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// A student's forgotten password: the website's request, which Mr Loay's
  /// team approves by hand. Asking again with the same number or email gives
  /// back the request already open.
  Future<PasswordRequest> askPasswordReset(String identifier) => _reset(
        () => _client.dio.post<dynamic>(
          '$_v1/auth/password-requests',
          data: {'identifier': identifier},
          options: Options(extra: const {'skipAuth': true}),
        ),
        PasswordRequest.fromJson,
      );

  /// Where the request stands now.
  Future<PasswordRequest> passwordRequest(String token) => _reset(
        () => _client.dio.get<dynamic>(
          '$_v1/auth/password-requests/$token',
          options: Options(extra: const {'skipAuth': true}),
        ),
        PasswordRequest.fromJson,
      );

  /// The new password, once approved: saved, and the student signed in.
  Future<StudentUser> resetPassword(String token, String password) async {
    final data = await _reset(
      () => _client.dio.post<dynamic>(
        '$_v1/auth/password-requests/$token',
        data: {'new_password': password},
        options: Options(extra: const {'skipAuth': true}),
      ),
      (j) => j,
    );
    return _session(data, parent: false);
  }

  Future<T> _reset<T>(
    Future<Response<dynamic>> Function() send,
    T Function(Map<String, dynamic>) read,
  ) async {
    try {
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        (await send()).data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ServerFailure(env.errorMessage ?? 'Something went wrong.');
      }
      return read(env.data!);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// A parent's new password, in place of the one the school set
  /// (`POST /parent/password`; the portal refuses everything until then).
  Future<void> setParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final res = await _client.dio.post<dynamic>(
        '$_v1/parent/password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
      final env = ApiEnvelope.from<Object?>(res.data, (j) => j);
      if (!env.success) {
        throw ValidationFailure(env.errorMessage ?? 'Could not change it.');
      }
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// How sign-in works today (`GET /auth/options`).
  Future<SignInOptions> options() async {
    try {
      final res = await _client.dio.get<dynamic>(
        '$_v1/auth/options',
        // The server may set parents' sign-in per store (Google Play by
        // password, the App Store by code).
        queryParameters: {'platform': Platform.isIOS ? 'ios' : 'android'},
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      return SignInOptions.fromJson(env.data ?? const {});
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<StudentUser> me() async {
    try {
      final res = await _client.dio.get<dynamic>('$_v1/auth/me');
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      // A refused session comes back as a 401, above. Anything else that is
      // not a profile says nothing about the session.
      if (!env.success || env.data == null) throw const ServerFailure();
      return StudentUser.fromJson(env.data!);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// Step 1 of parent passwordless login.
  ///
  /// Backend contract — `POST /auth/parent/otp/request`:
  ///   request:  { phone: '+201234567890' }
  ///   success:  { success: true, data: {
  ///                 otp_sent: true,
  ///                 expires_in: 300,        // seconds the code is valid
  ///                 resend_after: 60,       // seconds before user may resend
  ///                 linked_students: int    // count for UX hint (optional)
  ///              } }
  ///   not linked: 404 { success:false, error:{ code:'parent_not_linked',
  ///                                            message:'This number is not
  ///                                            linked to any student.' } }
  ///   rate limited: 429 { error:{ code:'otp_rate_limited',
  ///                               message:'Try again in N seconds.' } }
  ///
  /// Does NOT require auth — `skipAuth: true`.
  Future<ParentOtpRequest> requestParentOtp({required String phone}) async {
    try {
      final res = await _client.dio.post<dynamic>(
        '$_v1/auth/parent/otp/request',
        data: {'phone': phone},
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success) {
        throw ValidationFailure(env.errorMessage ?? 'Could not send code');
      }
      final data = env.data ?? const <String, dynamic>{};
      return ParentOtpRequest(
        expiresIn: (data['expires_in'] as num?)?.toInt() ?? 300,
        resendAfter: (data['resend_after'] as num?)?.toInt() ?? 60,
        linkedStudents: (data['linked_students'] as num?)?.toInt() ?? 0,
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// Step 2 of parent passwordless login.
  ///
  /// Backend contract — `POST /auth/parent/otp/verify`:
  ///   request:  { phone: '+201234567890', code: '123456',
  ///               device_id?: '...' }
  ///   success:  { success: true, data: {
  ///                 user: { id, role:'parent', name, phone, avatar_url, ... },
  ///                 access_token, refresh_token, expires_in,
  ///                 linked_students: [ { id, name, grade, avatar_url } ]
  ///              } }
  ///   bad code: 401 { error:{ code:'otp_invalid' | 'otp_expired',
  ///                           message:'...' } }
  ///   too many tries: 429 { error:{ code:'otp_too_many_attempts' } }
  Future<StudentUser> verifyParentOtp({
    required String phone,
    required String code,
    String? deviceId,
  }) async {
    try {
      final res = await _client.dio.post<dynamic>(
        '$_v1/auth/parent/otp/verify',
        data: {
          'phone': phone,
          'code': code,
          if (deviceId != null) 'device_id': deviceId,
        },
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(env.errorMessage ?? 'Invalid code');
      }
      final data = env.data!;
      final bundle = TokenBundle.fromAuthPayload(data);
      if (bundle == null) {
        throw const ServerFailure('Auth response missing tokens.');
      }
      await _tokens.save(bundle);
      final userJson = (data['user']) as Map?;
      if (userJson == null) return await me();
      // Merge top-level linked_students into the user map so StudentUser.fromJson
      // can parse them in one pass.
      final mergedJson = <String, dynamic>{
        ...Map<String, dynamic>.from(userJson),
        if (data['linked_students'] != null)
          'linked_students': data['linked_students'],
      };
      final user = StudentUser.fromJson(mergedJson);
      if (!user.isParent) {
        await _tokens.clear();
        throw const RoleFailure('This account is not a parent account.');
      }
      return user;
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<void> logout() async {
    try {
      await _client.dio.post<dynamic>('$_v1/auth/logout');
    } on DioException {
      // Best-effort — proceed with local clear regardless.
    } finally {
      await _tokens.clear();
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    String? confirmPassword,
  }) async {
    try {
      await _client.dio.post<dynamic>(
        '$_v1/student/profile/change-password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
          'confirm_password': confirmPassword ?? newPassword,
        },
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// `POST /auth/account/delete` — permanently deletes the signed-in account.
  ///
  /// Not deployed yet; the contract is docs/mobile/BACKEND_ACCOUNT_DELETION.md.
  /// Sends `password` for accounts that have one, and `confirm: "DELETE"` for
  /// the legacy social-login accounts that never set a password.
  ///
  /// Clears tokens only after the server confirms, mirroring [logout]. On a
  /// refusal — a wrong password, usually — it throws and changes nothing.
  Future<void> deleteAccount({String? password, String? confirmPhrase}) async {
    try {
      await _client.dio.post<dynamic>(
        '$_v1/auth/account/delete',
        data: {
          if (password != null) 'password': password,
          if (confirmPhrase != null) 'confirm': confirmPhrase,
        },
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
    await _tokens.clear();
  }

  /// `PATCH /student/profile/phone` — `{ phone, country_code? }`.
  /// Changing the phone resets `phone_verified` to false server-side.
  Future<void> changePhone(String phone, {String? countryCode}) async {
    try {
      await _client.dio.patch<dynamic>(
        '$_v1/student/profile/phone',
        data: {
          'phone': phone,
          if (countryCode != null) 'country_code': countryCode,
        },
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<StudentUser> createStudentUser({
    required String name,
    required String email,
    required String phone,
    required String countryCode,
    required String parentPhone,
    required String parentCountryCode,
    required String school,
    required int grade,
    required String password,
  }) async {
    try {
      final res = await _client.dio.post<dynamic>(
        '$_v1/auth/register',
        data: {
          'full_name': name,
          'name': name, // backwards-compatible alias
          'email': email,
          'phone': phone,
          'country_code': countryCode,
          'parent_phone': parentPhone,
          'parent_country_code': parentCountryCode,
          'school': school,
          'grade': grade,
          'password': password,
          'role': 'student',
        },
        options: Options(extra: const {'skipAuth': true}),
      );
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(env.errorMessage ?? 'Could not create user');
      }
      // Persist tokens if the backend returns them on register.
      final data = env.data!;
      final bundle = TokenBundle.fromAuthPayload(data);
      if (bundle != null) {
        await _tokens.save(bundle);
      }
      final userJson = (data['user'] ?? data['student']) as Map?;
      if (userJson != null) {
        return StudentUser.fromJson(Map<String, dynamic>.from(userJson));
      }
      // Fallback: return a minimal user; caller can refresh via me().
      return StudentUser(
        id: '',
        name: name,
        email: email,
        role: 'student',
        phone: phone,
        parentPhone: parentPhone,
        school: school,
        grade: grade.toString(),
      );
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<StudentUser> profile() async {
    try {
      final res = await _client.dio.get<dynamic>('$_v1/student/profile');
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(env.errorMessage ?? 'Could not load profile');
      }
      return StudentUser.fromJson(env.data!);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<StudentUser> updateProfile({
    String? name,
    String? email,
    String? phone,
    String? countryCode,
    String? parentPhone,
    String? parentCountryCode,
    String? school,
    int? grade,
  }) async {
    try {
      final data = <String, dynamic>{
        if (name != null) 'name': name,
        if (name != null) 'full_name': name,
        if (email != null) 'email': email,
        if (phone != null) 'phone': phone,
        if (countryCode != null) 'country_code': countryCode,
        if (parentPhone != null) 'parent_phone': parentPhone,
        if (parentCountryCode != null) 'parent_country_code': parentCountryCode,
        if (school != null) 'school': school,
        if (grade != null) 'grade': grade,
      };
      final res =
          await _client.dio.patch<dynamic>('$_v1/student/profile', data: data);
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success) {
        throw ValidationFailure(env.errorMessage ?? 'Could not update profile');
      }
      if (env.data == null) {
        return await profile();
      }
      return StudentUser.fromJson(env.data!);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  Future<String> uploadProfileImage(String filePath) async {
    try {
      final form = FormData.fromMap({
        'avatar': await MultipartFile.fromFile(filePath),
      });
      final res = await _client.dio
          .post<dynamic>('$_v1/student/profile/avatar', data: form);
      final env = ApiEnvelope.from<Map<String, dynamic>>(
        res.data,
        (j) => Map<String, dynamic>.from(j as Map),
      );
      if (!env.success || env.data == null) {
        throw ValidationFailure(
          env.errorMessage ?? 'Could not upload profile image',
        );
      }
      final url = env.data!['avatar_url']?.toString() ??
          env.data!['avatar']?.toString() ??
          '';
      if (url.isEmpty) {
        throw const ServerFailure('Upload response missing avatar_url');
      }
      return url;
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }
}

/// Result of a successful `requestParentOtp` call.
class ParentOtpRequest {
  const ParentOtpRequest({
    required this.expiresIn,
    required this.resendAfter,
    required this.linkedStudents,
  });
  final int expiresIn;
  final int resendAfter;
  final int linkedStudents;
}

/// What a sign-in attempt led to.
sealed class SignInStep {
  const SignInStep();
}

class SignedIn extends SignInStep {
  const SignedIn(this.user);
  final StudentUser user;
}

/// The password was right; the server sent a code to the account's number.
class CodeSent extends SignInStep {
  const CodeSent(this.challenge);
  final LoginChallenge challenge;
}

class LoginChallenge {
  const LoginChallenge({
    required this.id,
    required this.phoneHint,
    required this.expiresIn,
    required this.resendAfter,
    this.channel = 'whatsapp',
  });

  factory LoginChallenge.fromJson(Map<String, dynamic> j) => LoginChallenge(
        id: (j['challenge'] ?? '').toString(),
        phoneHint: (j['phone_hint'] ?? '').toString(),
        expiresIn: (j['expires_in'] as num?)?.toInt() ?? 300,
        resendAfter: (j['resend_after'] as num?)?.toInt() ?? 60,
        channel: (j['channel'] ?? 'whatsapp').toString(),
      );

  final String id;
  final String phoneHint;
  final int expiresIn;
  final int resendAfter;
  final String channel;
}

/// A student's request for a new password. [status] is pending, approved,
/// declined (with a [reason]), used or expired.
class PasswordRequest {
  const PasswordRequest({
    required this.token,
    required this.code,
    required this.status,
    this.reason,
  });

  factory PasswordRequest.fromJson(Map<String, dynamic> j) => PasswordRequest(
        token: (j['token'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        reason: j['reason']?.toString(),
      );

  final String token;

  /// What the student quotes to the team ("R-4K7P").
  final String code;
  final String status;
  final String? reason;
}

/// How the app's sign-in works today, set on the server (login_codes).
class SignInOptions {
  const SignInOptions({
    this.parentPassword = false,
    this.studentCode = false,
    this.parentCode = false,
  });

  factory SignInOptions.fromJson(Map<String, dynamic> j) => SignInOptions(
        parentPassword: j['parent_sign_in'] == 'password',
        studentCode: j['student_code'] == true,
        parentCode: j['parent_code'] == true,
      );

  /// Until the server answers, or offline: what each store's build uses
  /// (Android: parents by password; iPhone: by code, as App Review knows it).
  /// Shown from the first frame, so the form does not change under the parent.
  static final ofThisPhone = SignInOptions(parentPassword: !Platform.isIOS);

  /// Parents sign in with phone and password (else phone and a code).
  final bool parentPassword;
  final bool studentCode;
  final bool parentCode;
}
