import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../models/chat_models.dart';

class ChatRepository {
  ChatRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Future<ChatApiReply> sendMessage({
    required String message,
    String? roomId,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/api/chat',
      data: {
        'message': message.trim(),
        if (roomId != null && roomId.isNotEmpty) 'room_id': roomId,
      },
    );
    return ChatApiReply.fromJson(resp.data ?? const {});
  }

  Future<void> directExecuteSuggestedTool({
    required String toolName,
    String? roomId,
    Map<String, dynamic> toolParams = const {},
    String? reason,
  }) async {
    await _dio.post<Map<String, dynamic>>(
      '/api/recommendations/direct-execute',
      data: {
        'tool_name': toolName,
        if (roomId != null && roomId.isNotEmpty) 'room_id': roomId,
        'tool_params': toolParams,
        'action': 'approve',
        'reason': reason ?? 'Direct execution from Mobile AI Assistant',
      },
    );
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(dio: ref.watch(dioProvider));
});
