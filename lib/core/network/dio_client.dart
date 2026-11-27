import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';

typedef UnauthorizedSessionCallback = void Function();

/// Global notifier invoked when Central Backend returns HTTP 401 or WS 4001.
final unauthorizedSignalProvider = StateProvider<int>((ref) => 0);

Dio createCampusDio({
  required ServerEndpoints endpoints,
  required TokenVault vault,
  UnauthorizedSessionCallback? onUnauthorized,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: endpoints.apiBaseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 10),
      headers: const {
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await vault.readToken();
        if (token != null &&
            token.isNotEmpty &&
            !options.headers.containsKey('Authorization')) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (err, handler) async {
        final statusCode = err.response?.statusCode;
        final path = err.requestOptions.path;
        final isLoginCall = path.contains('/api/auth/login');
        if (statusCode == 401 && !isLoginCall) {
          await vault.clearAuthSession();
          onUnauthorized?.call();
        }
        handler.next(err);
      },
    ),
  );

  return dio;
}

String extractDioErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) {
        return detail;
      }
      if (detail is Map<String, dynamic> && detail['message'] is String) {
        return detail['message'] as String;
      }
      if (data['message'] is String) {
        return data['message'] as String;
      }
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError) {
      return 'Không thể kết nối tới Backend (${error.requestOptions.baseUrl}). '
          'Hãy kiểm tra Docker smartcampus-ai (:8001) và cấu hình IP 10.0.2.2 trên máy ảo Pixel.';
    }
    return error.message ?? 'Lỗi kết nối máy chủ SmartCampus';
  }
  if (error is FormatException) {
    return error.message;
  }
  return error.toString();
}

final dioProvider = Provider<Dio>((ref) {
  final endpoints = ref.watch(serverConfigProvider);
  final vault = ref.watch(tokenVaultProvider);
  return createCampusDio(
    endpoints: endpoints,
    vault: vault,
    onUnauthorized: () {
      ref.read(unauthorizedSignalProvider.notifier).update((s) => s + 1);
    },
  );
});
