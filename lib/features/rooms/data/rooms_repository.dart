import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../models/room_models.dart';

class RoomsRepository {
  RoomsRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<List<RoomModel>> getRooms() async {
    final resp = await _dio.get<List<dynamic>>('/api/rooms');
    final list = resp.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RoomModel.fromJson)
        .toList();
  }

  Future<RoomModel> getRoom(String roomId) async {
    final resp = await _dio.get<Map<String, dynamic>>('/api/rooms/$roomId');
    return RoomModel.fromJson(resp.data ?? const {});
  }

  Future<RoomModel> updateRoomMode(String roomId, String mode) async {
    final resp = await _dio.put<Map<String, dynamic>>(
      '/api/rooms/$roomId/state',
      data: {'mode': mode.toUpperCase()},
    );
    return RoomModel.fromJson(resp.data ?? const {});
  }

  Future<bool> toggleRoomFan(String roomId, bool fanOn) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/rooms/$roomId/fan',
      data: {'fan_on': fanOn},
    );
    return resp.data?['fan_on'] == true;
  }

  Future<bool> toggleRoomDoor(String roomId, bool doorLocked) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/rooms/$roomId/door',
      data: {'door_locked': doorLocked},
    );
    return resp.data?['door_locked'] == true;
  }

  Future<RoomTelemetryStats?> getRoomTelemetryStats(String roomId) async {
    final resp =
        await _dio.get<Map<String, dynamic>>('/api/telemetry/stats/$roomId');
    if (resp.data == null) return null;
    return RoomTelemetryStats.fromJson(resp.data!);
  }

  Future<List<RecentEventModel>> getRecentEvents({int limit = 10}) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/events/recent',
      queryParameters: {'limit': limit},
    );
    final list = resp.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RecentEventModel.fromJson)
        .toList();
  }

  Future<List<DeviceModel>> getDevices({String? roomId}) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/devices',
      queryParameters: {
        if (roomId != null && roomId.isNotEmpty) 'room_id': roomId,
      },
    );
    final list = resp.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DeviceModel.fromJson)
        .toList();
  }

  Future<DeviceModel> assignDeviceToRoom(
    String deviceId,
    String roomId,
  ) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/devices/$deviceId/assign',
      data: {'room_id': roomId},
    );
    return DeviceModel.fromJson(resp.data ?? const {});
  }
}

final roomsRepositoryProvider = Provider<RoomsRepository>((ref) {
  return RoomsRepository(dio: ref.watch(dioProvider));
});
