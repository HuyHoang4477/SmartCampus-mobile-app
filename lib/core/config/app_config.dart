import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/secure_storage_service.dart';

/// Default bridge IP from Android Studio Pixel Emulator (QEMU) to host machine port 8001.
/// Never hardcode `localhost` because on Android AVD `localhost` points to the virtual phone itself.
const String kDefaultPixelEmulatorApiUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8001',
);

const String kDefaultPixelEmulatorWsUrl = String.fromEnvironment(
  'WS_BASE_URL',
  defaultValue: '',
);

class ServerEndpoints {
  const ServerEndpoints({
    required this.apiBaseUrl,
    required this.wsCampusUrl,
  });

  final String apiBaseUrl;
  final String wsCampusUrl;

  factory ServerEndpoints.fromApiUrl(String rawApiUrl, {String? explicitWsUrl}) {
    final normalizedApi = normalizeApiBaseUrl(rawApiUrl);
    final wsUrl = (explicitWsUrl != null && explicitWsUrl.trim().isNotEmpty)
        ? normalizeWsCampusUrl(explicitWsUrl)
        : deriveWsCampusUrl(normalizedApi);
    return ServerEndpoints(
      apiBaseUrl: normalizedApi,
      wsCampusUrl: wsUrl,
    );
  }

  static String normalizeApiBaseUrl(String raw) {
    var cleaned = raw.trim();
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    if (!cleaned.startsWith('http://') && !cleaned.startsWith('https://')) {
      throw const FormatException('URL máy chủ phải bắt đầu bằng http:// hoặc https://');
    }
    if (cleaned.toLowerCase().endsWith('/api')) {
      cleaned = cleaned.substring(0, cleaned.length - 4);
    }
    return cleaned;
  }

  static String normalizeWsCampusUrl(String raw) {
    var cleaned = raw.trim();
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    if (!cleaned.startsWith('ws://') && !cleaned.startsWith('wss://')) {
      throw const FormatException('WebSocket URL phải bắt đầu bằng ws:// hoặc wss://');
    }
    if (!cleaned.endsWith('/ws/campus')) {
      if (cleaned.endsWith('/ws')) {
        cleaned = '$cleaned/campus';
      } else {
        cleaned = '$cleaned/ws/campus';
      }
    }
    return cleaned;
  }

  static String deriveWsCampusUrl(String normalizedApiBaseUrl) {
    if (normalizedApiBaseUrl.startsWith('https://')) {
      return 'wss://${normalizedApiBaseUrl.substring('https://'.length)}/ws/campus';
    }
    if (normalizedApiBaseUrl.startsWith('http://')) {
      return 'ws://${normalizedApiBaseUrl.substring('http://'.length)}/ws/campus';
    }
    return '$normalizedApiBaseUrl/ws/campus';
  }

  Uri buildWsUriWithToken(String? jwtToken) {
    final base = Uri.parse(wsCampusUrl);
    if (jwtToken == null || jwtToken.isEmpty) {
      return base;
    }
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        'token': jwtToken,
      },
    );
  }
}

class ServerConfigNotifier extends StateNotifier<ServerEndpoints> {
  ServerConfigNotifier(this._vault)
      : super(
          ServerEndpoints.fromApiUrl(
            kDefaultPixelEmulatorApiUrl,
            explicitWsUrl: kDefaultPixelEmulatorWsUrl,
          ),
        );

  final TokenVault _vault;

  Future<void> hydrate() async {
    final savedUrl = await _vault.readServerApiUrl();
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      try {
        state = ServerEndpoints.fromApiUrl(savedUrl);
      } catch (_) {
        // Ignore corrupted saved URL and retain default 10.0.2.2:8001
      }
    }
  }

  Future<void> updateServerApiUrl(String nextApiUrl) async {
    final nextEndpoints = ServerEndpoints.fromApiUrl(nextApiUrl);
    await _vault.writeServerApiUrl(nextEndpoints.apiBaseUrl);
    state = nextEndpoints;
  }

  Future<void> resetToPixelDefault() async {
    await _vault.writeServerApiUrl(null);
    state = ServerEndpoints.fromApiUrl(
      kDefaultPixelEmulatorApiUrl,
      explicitWsUrl: kDefaultPixelEmulatorWsUrl,
    );
  }
}

final serverConfigProvider =
    StateNotifierProvider<ServerConfigNotifier, ServerEndpoints>((ref) {
  final vault = ref.watch(tokenVaultProvider);
  return ServerConfigNotifier(vault);
});
