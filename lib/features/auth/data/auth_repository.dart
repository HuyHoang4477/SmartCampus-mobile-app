import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../models/user_model.dart';

class AuthRepository {
  AuthRepository({
    required Dio dio,
    required TokenVault vault,
  })  : _dio = dio,
        _vault = vault;

  final Dio _dio;
  final TokenVault _vault;

  /// Authenticates via Central Backend `POST /api/auth/login/json` (accepts username or email)
  /// and persists JWT + UserProfile in Android Keystore (`flutter_secure_storage`).
  /// Strictly requires explicit user credentials — never auto-logs in demo admin.
  Future<UserProfile> login({
    required String identifier,
    required String password,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/auth/login/json',
      data: {
        'email': identifier.trim(),
        'password': password,
      },
    );

    final tokenData = TokenResponse.fromJson(resp.data ?? const {});
    if (tokenData.accessToken.isEmpty) {
      throw const FormatException('Máy chủ không trả về access_token hợp lệ.');
    }

    await _vault.writeToken(tokenData.accessToken);
    final profile = await getMe();
    await _vault.writeUserJson(profile.toJsonString());
    return profile;
  }

  /// Registers a new student account via `POST /api/auth/signup`.
  Future<void> signUp({
    required String username,
    required String email,
    required String password,
    String? fullName,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/api/auth/signup',
      data: {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
        if (fullName != null && fullName.trim().isNotEmpty)
          'full_name': fullName.trim(),
        'role': 'student',
      },
    );
  }

  /// Fetches current user profile from `GET /api/auth/me`.
  Future<UserProfile> getMe() async {
    final resp = await _dio.get<Map<String, dynamic>>('/api/auth/me');
    final profile = UserProfile.fromJson(resp.data ?? const {});
    await _vault.writeUserJson(profile.toJsonString());
    return profile;
  }

  Future<void> logout() async {
    await _vault.clearAuthSession();
  }

  /// Probes Central Backend health from a candidate URL (e.g. `http://10.0.2.2:8001`).
  Future<bool> probeServerReachable(String candidateApiUrl) async {
    final normalized = ServerEndpoints.normalizeApiBaseUrl(candidateApiUrl);
    final probeDio = Dio(
      BaseOptions(
        baseUrl: normalized,
        connectTimeout: const Duration(seconds: 4),
        receiveTimeout: const Duration(seconds: 4),
      ),
    );
    try {
      final res = await probeDio.get<dynamic>('/api/system/health');
      return res.statusCode == 200;
    } catch (_) {
      try {
        final fallback = await probeDio.get<dynamic>('/');
        return fallback.statusCode == 200;
      } catch (_) {
        return false;
      }
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    dio: ref.watch(dioProvider),
    vault: ref.watch(tokenVaultProvider),
  );
});
