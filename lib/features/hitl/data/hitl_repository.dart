import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../models/recommendation_model.dart';

class HitlRepository {
  HitlRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  /// Fetches AI recommendations. Passing `status: ''` returns all statuses
  /// (since backend defaults omitted `status` param to `'pending'`).
  Future<List<RecommendationModel>> getRecommendations({
    String status = '',
  }) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/recommendations',
      queryParameters: {'status': status},
    );
    final raw = resp.data ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(RecommendationModel.fromJson)
        .toList();
  }

  Future<bool> getHitlStatus() async {
    final resp =
        await _dio.get<Map<String, dynamic>>('/api/recommendations/hitl/status');
    return resp.data?['hitl_enabled'] != false;
  }

  Future<bool> toggleHitl({bool? enabled}) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/recommendations/hitl/toggle',
      data: {
        if (enabled != null) 'enabled': enabled,
      },
    );
    return resp.data?['hitl_enabled'] == true;
  }

  Future<RecommendationModel> executeRecommendation({
    required String recId,
    required String action,
    String? notes,
    String? payloadHash,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/recommendations/$recId/execute',
      data: {
        'action': action,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (payloadHash != null && payloadHash.isNotEmpty)
          'payload_hash': payloadHash,
      },
    );
    return RecommendationModel.fromJson(resp.data ?? const {});
  }

  Future<RecommendationModel> simulateAlert({
    String? roomId,
    String message =
        'Phát hiện bất thường nhiệt/khói tại phòng học — yêu cầu xác minh SOP',
    String level = 'warning',
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/recommendations/simulate-alert',
      data: {
        if (roomId != null && roomId.isNotEmpty) 'room_id': roomId,
        'message': message,
        'level': level,
      },
    );
    return RecommendationModel.fromJson(resp.data ?? const {});
  }
}

final hitlRepositoryProvider = Provider<HitlRepository>((ref) {
  return HitlRepository(dio: ref.watch(dioProvider));
});
