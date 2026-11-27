import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../data/auth_repository.dart';
import '../models/user_model.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticating,
  authenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
  });

  const AuthState.initializing() : this(status: AuthStatus.initializing);

  const AuthState.unauthenticated({String? errorMessage})
      : this(status: AuthStatus.unauthenticated, errorMessage: errorMessage);

  const AuthState.authenticating() : this(status: AuthStatus.authenticating);

  const AuthState.authenticated(UserProfile user)
      : this(status: AuthStatus.authenticated, user: user);

  final AuthStatus status;
  final UserProfile? user;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;
}

class AuthController extends StateNotifier<AuthState> {
  AuthController({
    required AuthRepository repository,
    required TokenVault vault,
    required ServerConfigNotifier serverConfigNotifier,
  })  : _repository = repository,
        _vault = vault,
        _serverConfigNotifier = serverConfigNotifier,
        super(const AuthState.initializing());

  final AuthRepository _repository;
  final TokenVault _vault;
  final ServerConfigNotifier _serverConfigNotifier;

  Future<void> initialize() async {
    await _serverConfigNotifier.hydrate();
    final existingToken = await _vault.readToken();
    if (existingToken == null || existingToken.isEmpty) {
      state = const AuthState.unauthenticated();
      return;
    }

    // Attempt to verify token with /api/auth/me; fall back to cached profile if temporarily offline
    final cachedProfile =
        UserProfile.tryParseJsonString(await _vault.readUserJson());
    try {
      final freshProfile = await _repository.getMe();
      state = AuthState.authenticated(freshProfile);
    } catch (err) {
      final latestToken = await _vault.readToken();
      if (latestToken == null || latestToken.isEmpty) {
        // Token was cleared by 401 interceptor
        state = const AuthState.unauthenticated(
          errorMessage: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        );
      } else if (cachedProfile != null) {
        state = AuthState.authenticated(cachedProfile);
      } else {
        await _vault.clearAuthSession();
        state = const AuthState.unauthenticated();
      }
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
  }) async {
    state = const AuthState.authenticating();
    try {
      final user = await _repository.login(
        identifier: identifier,
        password: password,
      );
      state = AuthState.authenticated(user);
      return true;
    } catch (err) {
      state = AuthState.unauthenticated(
        errorMessage: extractDioErrorMessage(err),
      );
      return false;
    }
  }

  Future<String?> registerStudent({
    required String username,
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      await _repository.signUp(
        username: username,
        email: email,
        password: password,
        fullName: fullName,
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  Future<void> logout({String? reason}) async {
    await _repository.logout();
    state = AuthState.unauthenticated(errorMessage: reason);
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  final controller = AuthController(
    repository: ref.watch(authRepositoryProvider),
    vault: ref.watch(tokenVaultProvider),
    serverConfigNotifier: ref.read(serverConfigProvider.notifier),
  );

  ref.listen<int>(unauthorizedSignalProvider, (prev, next) {
    if (next != prev && next > 0) {
      controller.logout(
        reason: 'Phiên JWT không hợp lệ hoặc đã hết hạn (401/4001).',
      );
    }
  });

  return controller;
});

/// Listenable bridge so GoRouter refreshes automatically when AuthState changes.
class RouterAuthRefreshNotifier extends ChangeNotifier {
  RouterAuthRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authControllerProvider, (_, __) {
      notifyListeners();
    });
  }
}

final routerRefreshNotifierProvider = Provider<RouterAuthRefreshNotifier>((ref) {
  return RouterAuthRefreshNotifier(ref);
});
