import 'dart:async';
import 'package:dio/dio.dart';
import '../core/env.dart';
import 'storage_service.dart';

class ApiClient {
  final Dio dio;
  final StorageService storage;

  String? _access;
  String? _refresh;
  Completer<void>? _refreshing;

  ApiClient({required this.storage})
      : dio = Dio(BaseOptions(
    baseUrl: Env.baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
    // Для Django/DRF часто требуется:
    headers: {'Accept': 'application/json'},
  )) {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        _access ??= await storage.readAccess();
        if (_access != null && _access!.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $_access';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          final retried = await _handle401AndRetry(error);
          if (retried != null) return handler.resolve(retried);
        }
        handler.next(error);
      },
    ));
  }

  Future<Response<dynamic>?> _handle401AndRetry(DioError err) async {
    // Если уже идет refresh — ждём его
    if (_refreshing != null) {
      await _refreshing!.future;
      // Пытаемся повторить запрос с новым токеном
      try {
        return await dio.fetch(err.requestOptions);
      } catch (_) {
        return null;
      }
    }

    _refreshing = Completer<void>();
    try {
      _refresh ??= await storage.readRefresh();
      if (_refresh == null || _refresh!.isEmpty) {
        // Нет refresh — выходим
        _refreshing!.complete();
        _refreshing = null;
        return null;
      }

      final resp = await Dio(BaseOptions(baseUrl: Env.baseUrl)).post(
        '/auth/jwt/refresh/',
        data: {'refresh': _refresh},
        options: Options(headers: {'Accept': 'application/json'}),
      );

      final newAccess = resp.data['access'] as String?;
      if (newAccess == null || newAccess.isEmpty) {
        _refreshing!.complete();
        _refreshing = null;
        return null;
      }

      _access = newAccess;
      await storage.saveTokens(_access!, _refresh!);

      _refreshing!.complete();
      _refreshing = null;

      // Повторяем изначальный запрос
      try {
        final clone = await dio.fetch(err.requestOptions);
        return clone;
      } catch (_) {
        return null;
      }
    } catch (_) {
      _refreshing!.complete();
      _refreshing = null;
      return null;
    }
  }

  Future<void> setTokens({required String access, required String refresh}) async {
    _access = access;
    _refresh = refresh;
    await storage.saveTokens(access, refresh);
  }

  Future<void> clearAuth() async {
    _access = null;
    _refresh = null;
    await storage.clearTokens();
  }
}
