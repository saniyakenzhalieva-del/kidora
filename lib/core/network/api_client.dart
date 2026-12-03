import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/token_storage.dart';

/// Боевой сервер Kidora. Пока по http по IP — когда появится домен с HTTPS,
/// заменить здесь и убрать исключения для http в Info.plist и
/// android/app/src/main/res/xml/network_security_config.xml.
const productionBaseUrl = 'http://94.141.234.46:8080';

/// Адрес API. По умолчанию — сервер [productionBaseUrl].
/// Локальный бэкенд: `flutter run --dart-define=API_BASE_URL=local`
/// (iOS-симулятор → localhost, Android-эмулятор → 10.0.2.2)
/// или любой адрес: `--dart-define=API_BASE_URL=http://192.168.1.10:8080`.
String resolveBaseUrl() {
  const fromEnv = String.fromEnvironment('API_BASE_URL');
  if (fromEnv == 'local') {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }
  if (fromEnv.isNotEmpty) return fromEnv;
  return productionBaseUrl;
}

class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status, this.field});

  final String code;
  final String message;
  final int? status;
  final String? field;

  bool get isNetwork => code == 'network';
  bool get isUnauthorized => status == 401;

  @override
  String toString() => 'ApiException($code, $message)';
}

/// HTTP-клиент: подставляет access-токен, на 401 один раз обновляет пару
/// токенов (общий refresh для всех параллельных запросов) и повторяет запрос.
class ApiClient {
  ApiClient({required this.storage, String? baseUrl, Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl ?? resolveBaseUrl(),
              connectTimeout: const Duration(seconds: 10),
              // AI-помощник отвечает до ~25 с.
              receiveTimeout: const Duration(seconds: 35),
              contentType: Headers.jsonContentType,
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(onRequest: _onRequest, onError: _onError),
    );
  }

  final Dio dio;
  final TokenStorage storage;

  /// Вызывается, когда refresh не удался — сессию надо завершить.
  VoidCallback? onSessionExpired;

  Completer<bool>? _refreshing;

  static const _skipAuth = 'skipAuth';
  static const _retried = 'retried';

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) => _send(() => dio.get<dynamic>(path, queryParameters: query));

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    bool auth = true,
  }) => _send(
    () => dio.post<dynamic>(
      path,
      data: body ?? {},
      options: Options(extra: {_skipAuth: !auth}),
    ),
  );

  Future<Map<String, dynamic>> patch(String path, {Object? body}) =>
      _send(() => dio.patch<dynamic>(path, data: body ?? {}));

  Future<Map<String, dynamic>> put(String path, {Object? body}) =>
      _send(() => dio.put<dynamic>(path, data: body ?? {}));

  Future<void> delete(String path) => _send(() => dio.delete<dynamic>(path));

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      final res = await request();
      final data = res.data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<void> _onRequest(RequestOptions o, RequestInterceptorHandler h) async {
    if (o.extra[_skipAuth] != true) {
      final t = await storage.read();
      if (t != null) o.headers['Authorization'] = 'Bearer ${t.access}';
    }
    h.next(o);
  }

  Future<void> _onError(DioException e, ErrorInterceptorHandler h) async {
    final o = e.requestOptions;
    if (e.response?.statusCode != 401 ||
        o.extra[_skipAuth] == true ||
        o.extra[_retried] == true) {
      return h.next(e);
    }
    if (!await _refresh()) return h.next(e);

    final t = await storage.read();
    o.headers['Authorization'] = 'Bearer ${t!.access}';
    o.extra[_retried] = true;
    try {
      h.resolve(await dio.fetch<dynamic>(o));
    } on DioException catch (err) {
      h.next(err);
    }
  }

  Future<bool> _refresh() async {
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight.future;
    final c = _refreshing = Completer<bool>();
    try {
      final t = await storage.read();
      if (t == null) {
        c.complete(false);
        return false;
      }
      final res = await dio.post<dynamic>(
        '/v1/auth/refresh',
        data: {'refresh_token': t.refresh},
        options: Options(extra: {_skipAuth: true}),
      );
      final tokens =
          (res.data as Map<String, dynamic>)['tokens'] as Map<String, dynamic>;
      await storage.save(
        SessionTokens(
          access: tokens['access_token'] as String,
          refresh: tokens['refresh_token'] as String,
          role: t.role,
        ),
      );
      c.complete(true);
      return true;
    } on DioException catch (e) {
      // Сеть недоступна — не разлогиниваем, просто запрос упадёт.
      final expired = e.response?.statusCode == 401;
      if (expired) {
        await storage.clear();
        onSessionExpired?.call();
      }
      c.complete(false);
      return false;
    } finally {
      _refreshing = null;
    }
  }

  ApiException _toApiException(DioException e) {
    final res = e.response;
    if (res == null) {
      return const ApiException(
        'network',
        'Нет связи с сервером. Проверьте интернет.',
      );
    }
    final data = res.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      return ApiException(
        err['code'] as String? ?? 'error',
        err['message'] as String? ?? 'Ошибка сервера',
        status: res.statusCode,
        field: err['field'] as String?,
      );
    }
    return ApiException(
      'http_${res.statusCode}',
      'Ошибка сервера (${res.statusCode})',
      status: res.statusCode,
    );
  }
}
