import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';
import 'dio_client.dart';

abstract class CampusWsClient {
  Stream<Map<String, dynamic>> get messages;
  Stream<bool> get connectionStatus;
  bool get isConnected;

  Future<void> connect();
  Future<void> disconnect();
  void sendJson(Map<String, dynamic> payload);

  void subscribeRoom(String roomId) {
    sendJson({'action': 'subscribe', 'room_id': roomId});
  }

  void unsubscribeRoom(String roomId) {
    sendJson({'action': 'unsubscribe', 'room_id': roomId});
  }

  void ping() {
    sendJson({'action': 'ping'});
  }

  void onAppResumed() {
    if (!isConnected) {
      unawaited(connect());
    } else {
      ping();
    }
  }

  void dispose();
}

/// Real WebSocket tunnel client connecting to `ws://10.0.2.2:8001/ws/campus?token=<JWT>`.
class WebSocketChannelCampusWsClient extends CampusWsClient {
  WebSocketChannelCampusWsClient({
    required ServerEndpoints Function() getEndpoints,
    required TokenVault vault,
    required void Function() onInvalidTokenClose,
  })  : _getEndpoints = getEndpoints,
        _vault = vault,
        _onInvalidTokenClose = onInvalidTokenClose;

  final ServerEndpoints Function() _getEndpoints;
  final TokenVault _vault;
  final void Function() _onInvalidTokenClose;

  final _messageCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _statusCtrl = StreamController<bool>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSub;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  bool _connected = false;
  bool _manuallyClosed = false;
  bool _disposed = false;

  @override
  Stream<Map<String, dynamic>> get messages => _messageCtrl.stream;

  @override
  Stream<bool> get connectionStatus => _statusCtrl.stream;

  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    if (_disposed || _connected) return;
    _manuallyClosed = false;
    _reconnectTimer?.cancel();

    final token = await _vault.readToken();
    if (_disposed) return;

    final wsUri = _getEndpoints().buildWsUriWithToken(token);
    try {
      final channel = WebSocketChannel.connect(wsUri);
      _channel = channel;

      _channelSub?.cancel();
      _channelSub = channel.stream.listen(
        (dynamic raw) {
          if (!_connected) {
            _setConnected(true);
          }
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic>) {
                if (decoded['type'] == 'connected') {
                  _setConnected(true);
                }
                _messageCtrl.add(decoded);
              }
            } catch (_) {
              // Ignore non-JSON frames
            }
          }
        },
        onDone: () {
          final closeCode = channel.closeCode;
          _setConnected(false);
          if (closeCode == 4001) {
            // Backend closed with 4001: Invalid/expired JWT
            _manuallyClosed = true;
            _onInvalidTokenClose();
            return;
          }
          if (!_manuallyClosed && !_disposed) {
            _scheduleReconnect();
          }
        },
        onError: (_) {
          _setConnected(false);
          if (!_manuallyClosed && !_disposed) {
            _scheduleReconnect();
          }
        },
      );

      _startHeartbeat();
    } catch (_) {
      _setConnected(false);
      if (!_manuallyClosed && !_disposed) {
        _scheduleReconnect();
      }
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_connected) {
        ping();
      }
    });
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (!_manuallyClosed && !_disposed) {
        unawaited(connect());
      }
    });
  }

  void _setConnected(bool next) {
    if (_connected == next || _disposed) return;
    _connected = next;
    _statusCtrl.add(next);
  }

  @override
  Future<void> disconnect() async {
    _manuallyClosed = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    await _channelSub?.cancel();
    _channelSub = null;
    await _channel?.sink.close();
    _channel = null;
    _setConnected(false);
  }

  @override
  void sendJson(Map<String, dynamic> payload) {
    final ch = _channel;
    if (ch == null) return;
    try {
      ch.sink.add(jsonEncode(payload));
    } catch (_) {
      // Ignore transient sink write error while reconnecting
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _channelSub?.cancel();
    _channel?.sink.close();
    _messageCtrl.close();
    _statusCtrl.close();
  }
}

/// Deterministic controllable WebSocket client for widget & unit tests.
class FakeCampusWsClient extends CampusWsClient {
  final _messageCtrl = StreamController<Map<String, dynamic>>.broadcast();
  final _statusCtrl = StreamController<bool>.broadcast();
  final List<Map<String, dynamic>> sentPayloads = [];
  bool _connected = false;

  @override
  Stream<Map<String, dynamic>> get messages => _messageCtrl.stream;

  @override
  Stream<bool> get connectionStatus => _statusCtrl.stream;

  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    _connected = true;
    _statusCtrl.add(true);
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _statusCtrl.add(false);
  }

  @override
  void sendJson(Map<String, dynamic> payload) {
    sentPayloads.add(payload);
  }

  void emitServerMessage(Map<String, dynamic> message) {
    _messageCtrl.add(message);
  }

  void emitConnectionStatus(bool connected) {
    _connected = connected;
    _statusCtrl.add(connected);
  }

  @override
  void dispose() {
    _messageCtrl.close();
    _statusCtrl.close();
  }
}

final campusWsClientProvider = Provider<CampusWsClient>((ref) {
  final vault = ref.watch(tokenVaultProvider);
  final client = WebSocketChannelCampusWsClient(
    getEndpoints: () => ref.read(serverConfigProvider),
    vault: vault,
    onInvalidTokenClose: () {
      ref.read(unauthorizedSignalProvider.notifier).update((s) => s + 1);
    },
  );

  // Connect automatically when authenticated; disconnect on logout
  ref.listen<AuthState>(authControllerProvider, (prev, next) {
    if (next.isAuthenticated) {
      unawaited(client.connect());
    } else {
      unawaited(client.disconnect());
    }
  }, fireImmediately: true);

  // Reconnect if Server IP changes while authenticated
  ref.listen<ServerEndpoints>(serverConfigProvider, (prev, next) {
    if (prev?.wsCampusUrl != next.wsCampusUrl &&
        ref.read(authControllerProvider).isAuthenticated) {
      unawaited(client.disconnect().then((_) => client.connect()));
    }
  });

  ref.onDispose(client.dispose);
  return client;
});

final wsConnectedStreamProvider = StreamProvider<bool>((ref) async* {
  final ws = ref.watch(campusWsClientProvider);
  yield ws.isConnected;
  yield* ws.connectionStatus;
});
