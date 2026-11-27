import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../models/session_models.dart';

class SessionsRepository {
  SessionsRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<List<RoomSessionModel>> getSessions({
    String? roomId,
    bool activeOnly = false,
  }) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/sessions',
      queryParameters: {
        if (roomId != null && roomId.isNotEmpty) 'room_id': roomId,
        'active_only': activeOnly,
      },
    );
    final raw = resp.data ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(RoomSessionModel.fromJson)
        .toList();
  }

  Future<RoomSessionModel> createSession({
    required String roomId,
    String mode = 'LECTURE',
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/sessions',
      data: {
        'room_id': roomId,
        'mode': mode,
      },
    );
    return RoomSessionModel.fromJson(resp.data ?? const {});
  }

  Future<RoomSessionModel> closeSession(String sessionId) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/sessions/$sessionId/close',
    );
    return RoomSessionModel.fromJson(resp.data ?? const {});
  }

  Future<List<AttendanceRecordModel>> getSessionAttendance(
    String sessionId,
  ) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/sessions/$sessionId/attendance',
    );
    final raw = resp.data ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(AttendanceRecordModel.fromJson)
        .toList();
  }
}

final sessionsRepositoryProvider = Provider<SessionsRepository>((ref) {
  return SessionsRepository(dio: ref.watch(dioProvider));
});
