import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/campus_ws_service.dart';
import '../../../core/network/dio_client.dart';
import '../data/rooms_repository.dart';
import '../models/room_models.dart';

class RoomsState {
  const RoomsState({
    this.rooms = const [],
    this.recentEvents = const [],
    this.devices = const [],
    this.isLoading = false,
    this.errorMessage,
    this.modeFilter = 'ALL',
  });

  final List<RoomModel> rooms;
  final List<RecentEventModel> recentEvents;
  final List<DeviceModel> devices;
  final bool isLoading;
  final String? errorMessage;
  final String modeFilter;

  List<RoomModel> get filteredRooms {
    if (modeFilter == 'ALL') return rooms;
    return rooms
        .where((r) => r.mode.toUpperCase() == modeFilter.toUpperCase())
        .toList();
  }

  int get warningCount => rooms.where((r) => r.isWarning).length;
  int get activeCount =>
      rooms.where((r) => r.mode.toUpperCase() != 'SAVING').length;
  int get onlineDevicesCount => devices.where((d) => d.isOnline).length;

  RoomsState copyWith({
    List<RoomModel>? rooms,
    List<RecentEventModel>? recentEvents,
    List<DeviceModel>? devices,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? modeFilter,
  }) {
    return RoomsState(
      rooms: rooms ?? this.rooms,
      recentEvents: recentEvents ?? this.recentEvents,
      devices: devices ?? this.devices,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      modeFilter: modeFilter ?? this.modeFilter,
    );
  }
}

class RoomsController extends StateNotifier<RoomsState> {
  RoomsController({
    required RoomsRepository repository,
    required CampusWsClient wsClient,
  })  : _repository = repository,
        _wsClient = wsClient,
        super(const RoomsState()) {
    _wsSub = _wsClient.messages.listen(_handleWsMessage);
  }

  final RoomsRepository _repository;
  final CampusWsClient _wsClient;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  static const Set<String> _roomWsTypes = {
    'room_telemetry',
    'room_mode_changed',
    'room_state_change',
    'fsm_transition',
    'telemetry_environment',
    'telemetry_occupancy',
    'room_command',
  };

  void _handleWsMessage(Map<String, dynamic> msg) {
    final type = (msg['type'] ?? '').toString();
    if (!_roomWsTypes.contains(type)) return;

    final inner = msg['data'] is Map<String, dynamic>
        ? msg['data'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final targetRoomId = (msg['room_id'] ?? inner['room_id'])?.toString();
    if (targetRoomId == null || targetRoomId.isEmpty) return;

    final updated = state.rooms.map((room) {
      if (!room.matchesRoomId(targetRoomId)) return room;
      return room.applyRealtimePatch(msg);
    }).toList();

    state = state.copyWith(rooms: updated);
  }

  Future<void> loadAll({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final results = await Future.wait([
        _repository.getRooms(),
        _repository.getRecentEvents(limit: 8),
        _repository.getDevices(),
      ]);

      state = state.copyWith(
        rooms: results[0] as List<RoomModel>,
        recentEvents: results[1] as List<RecentEventModel>,
        devices: results[2] as List<DeviceModel>,
        isLoading: false,
        clearError: true,
      );
    } catch (err) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: extractDioErrorMessage(err),
      );
    }
  }

  void setModeFilter(String filter) {
    state = state.copyWith(modeFilter: filter);
  }

  Future<String?> changeRoomMode(String roomId, String nextMode) async {
    final current = state.rooms.where((r) => r.id == roomId).firstOrNull;
    // FR-FSM-03: LOCK cannot be overridden by EMERGENCY
    if (current != null &&
        current.mode == 'LOCK' &&
        nextMode.toUpperCase() == 'EMERGENCY') {
      return 'Không thể chuyển sang EMERGENCY khi phòng đang khóa an ninh (LOCK).';
    }

    try {
      final updatedRoom = await _repository.updateRoomMode(roomId, nextMode);
      state = state.copyWith(
        rooms: state.rooms
            .map((r) => r.id == roomId ? updatedRoom : r)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  Future<String?> toggleFan(String roomId, bool fanOn) async {
    try {
      final confirmed = await _repository.toggleRoomFan(roomId, fanOn);
      state = state.copyWith(
        rooms: state.rooms
            .map((r) => r.id == roomId ? r.copyWith(fanOn: confirmed) : r)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  Future<String?> toggleDoor(String roomId, bool doorLocked) async {
    try {
      final confirmed = await _repository.toggleRoomDoor(roomId, doorLocked);
      state = state.copyWith(
        rooms: state.rooms
            .map((r) => r.id == roomId ? r.copyWith(doorLocked: confirmed) : r)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final roomsControllerProvider =
    StateNotifierProvider<RoomsController, RoomsState>((ref) {
  final controller = RoomsController(
    repository: ref.watch(roomsRepositoryProvider),
    wsClient: ref.watch(campusWsClientProvider),
  );
  unawaited(controller.loadAll());
  return controller;
});

final roomTelemetryStatsProvider =
    FutureProvider.autoDispose.family<RoomTelemetryStats?, String>(
  (ref, roomId) {
    return ref.watch(roomsRepositoryProvider).getRoomTelemetryStats(roomId);
  },
);
