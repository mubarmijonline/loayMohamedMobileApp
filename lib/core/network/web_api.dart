import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../env/app_env.dart';
import '../error/error_mapper.dart';
import '../providers.dart';
import 'api_client.dart';
import 'api_envelope.dart';

/// The website's own student and parent API, reached with the app's token.
///
/// The server's `/api/v1/web/<path>` runs the website route
/// `/api/student/<path>` (a student) or `/api/parent/<path>` (a parent) as
/// the signed-in user, so every website feature works here with the same
/// rules and the same JSON. Shapes are the website's: see
/// `loay_mohamed/frontend/student-portal/src/api.ts` and the parent portal's.
class WebApi {
  WebApi(this._client);
  final ApiClient _client;

  String get _base => '${AppEnv.I.apiV1Prefix}/web';

  /// A website path in any of its spellings, as an app path:
  /// `/api/student/session-pdfs/1/file`, `/api/parent/me` or `classes`.
  String path(String p) {
    var rest = p.trim();
    for (final prefix in ['/api/student/', '/api/parent/']) {
      if (rest.startsWith(prefix)) {
        rest = rest.substring(prefix.length);
        break;
      }
    }
    while (rest.startsWith('/')) {
      rest = rest.substring(1);
    }
    return '$_base/$rest';
  }

  T _unwrap<T>(Response<dynamic> res, T Function(Object? data) parse) {
    final env = ApiEnvelope.from<Object?>(res.data, (j) => j);
    if (!env.success) {
      throw ErrorMapper.fromObject(
        DioException(
          requestOptions: res.requestOptions,
          response: res,
          type: DioExceptionType.badResponse,
        ),
      );
    }
    return parse(env.data);
  }

  Future<T> get<T>(
    String p,
    T Function(Object? data) parse, {
    Map<String, dynamic>? query,
  }) async {
    final Response<dynamic> res;
    try {
      res = await _client.dio.get<dynamic>(path(p), queryParameters: query);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
    return _unwrap(res, parse);
  }

  Future<T> post<T>(
    String p, {
    Object? body,
    T Function(Object? data)? parse,
  }) async {
    final Response<dynamic> res;
    try {
      res = await _client.dio.post<dynamic>(path(p), data: body ?? {});
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
    return _unwrap(res, parse ?? (d) => d as T);
  }

  Future<T> patch<T>(
    String p, {
    Object? body,
    T Function(Object? data)? parse,
  }) async {
    final Response<dynamic> res;
    try {
      res = await _client.dio.patch<dynamic>(path(p), data: body ?? {});
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
    return _unwrap(res, parse ?? (d) => d as T);
  }

  Future<void> delete(String p) async {
    try {
      final res = await _client.dio.delete<dynamic>(path(p));
      _unwrap(res, (d) => d);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }

  /// A file the website serves (a PDF, a thumbnail).
  ///
  /// Many of these answer with a 302 to a link signed for an hour in R2
  /// (server milestone 75). That link carries its own signature: it is
  /// fetched with no Authorization header, which must never leave our
  /// origin and could make R2 refuse the request.
  Future<Uint8List> bytes(String p, {Map<String, dynamic>? query}) async {
    try {
      final res = await _client.dio.get<List<int>>(
        path(p),
        queryParameters: query,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: false,
          validateStatus: (s) => s != null && s >= 200 && s < 400,
        ),
      );
      final status = res.statusCode ?? 0;
      if (status >= 300) {
        final to = res.headers.value('location');
        if (to == null) throw ErrorMapper.fromObject('No file');
        final plain = Dio(
          BaseOptions(
            connectTimeout: _client.dio.options.connectTimeout,
            receiveTimeout: const Duration(minutes: 2),
          ),
        );
        final moved = await plain.get<List<int>>(
          Uri.parse(_client.dio.options.baseUrl).resolve(to).toString(),
          options: Options(responseType: ResponseType.bytes),
        );
        return Uint8List.fromList(moved.data ?? const []);
      }
      return Uint8List.fromList(res.data ?? const []);
    } on DioException catch (e) {
      throw ErrorMapper.fromDio(e);
    }
  }
}

final webApiProvider =
    Provider<WebApi>((ref) => WebApi(ref.read(apiClientProvider)));
