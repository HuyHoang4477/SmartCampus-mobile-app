import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../models/rfid_models.dart';

class RfidRepository {
  RfidRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<List<CardRegistrationRequestModel>> getRegistrationRequests({
    String? status,
  }) async {
    final resp = await _dio.get<List<dynamic>>(
      '/api/rfid/requests',
      queryParameters: {
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
      },
    );
    final raw = resp.data ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(CardRegistrationRequestModel.fromJson)
        .toList();
  }

  Future<CardRegistrationRequestModel> approveCard({
    required String requestId,
    required String fullName,
    required String username,
    required String role,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/rfid/requests/$requestId/approve',
      data: {
        'full_name': fullName.trim(),
        'username': username.trim(),
        'role': role,
      },
    );
    return CardRegistrationRequestModel.fromJson(resp.data ?? const {});
  }

  Future<CardRegistrationRequestModel> rejectCard({
    required String requestId,
    String? reason,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/rfid/requests/$requestId/reject',
      data: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return CardRegistrationRequestModel.fromJson(resp.data ?? const {});
  }

  Future<String> simulateCorridorScan() async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/rfid/requests/simulate',
      data: const <String, dynamic>{},
    );
    return (resp.data?['card_uid'] ?? 'RFID_SIM').toString();
  }
}

final rfidRepositoryProvider = Provider<RfidRepository>((ref) {
  return RfidRepository(dio: ref.watch(dioProvider));
});
