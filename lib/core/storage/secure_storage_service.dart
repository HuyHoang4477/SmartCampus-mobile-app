import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenVault {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<String?> readUserJson();
  Future<void> writeUserJson(String userJson);
  Future<void> clearAuthSession();
  Future<String?> readServerApiUrl();
  Future<void> writeServerApiUrl(String? apiUrl);
}

/// Hardware-backed encrypted Keystore/Keychain storage for SmartCampus JWT & User Profile.
class SecureStorageService implements TokenVault {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
              ),
            );

  static const String _kJwtKey = 'smartcampus_secure_jwt';
  static const String _kUserKey = 'smartcampus_secure_user';
  static const String _kServerUrlKey = 'smartcampus_server_api_url';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _kJwtKey);

  @override
  Future<void> writeToken(String token) =>
      _storage.write(key: _kJwtKey, value: token);

  @override
  Future<String?> readUserJson() => _storage.read(key: _kUserKey);

  @override
  Future<void> writeUserJson(String userJson) =>
      _storage.write(key: _kUserKey, value: userJson);

  @override
  Future<void> clearAuthSession() async {
    await _storage.delete(key: _kJwtKey);
    await _storage.delete(key: _kUserKey);
  }

  @override
  Future<String?> readServerApiUrl() => _storage.read(key: _kServerUrlKey);

  @override
  Future<void> writeServerApiUrl(String? apiUrl) async {
    if (apiUrl == null || apiUrl.trim().isEmpty) {
      await _storage.delete(key: _kServerUrlKey);
    } else {
      await _storage.write(key: _kServerUrlKey, value: apiUrl.trim());
    }
  }
}

/// Deterministic in-memory vault used strictly inside automated unit & widget tests.
class InMemoryTokenVault implements TokenVault {
  String? _token;
  String? _userJson;
  String? _serverUrl;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async {
    _token = token;
  }

  @override
  Future<String?> readUserJson() async => _userJson;

  @override
  Future<void> writeUserJson(String userJson) async {
    _userJson = userJson;
  }

  @override
  Future<void> clearAuthSession() async {
    _token = null;
    _userJson = null;
  }

  @override
  Future<String?> readServerApiUrl() async => _serverUrl;

  @override
  Future<void> writeServerApiUrl(String? apiUrl) async {
    _serverUrl = (apiUrl == null || apiUrl.trim().isEmpty) ? null : apiUrl.trim();
  }
}

final tokenVaultProvider = Provider<TokenVault>((ref) {
  return SecureStorageService();
});
