import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../data/chat_repository.dart';
import '../models/chat_models.dart';

class ChatState {
  const ChatState({
    required this.messages,
    this.isSending = false,
    this.selectedRoomId,
    this.errorMessage,
  });

  final List<ChatMessageItem> messages;
  final bool isSending;
  final String? selectedRoomId;
  final String? errorMessage;

  ChatState copyWith({
    List<ChatMessageItem>? messages,
    bool? isSending,
    String? selectedRoomId,
    bool clearRoom = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      selectedRoomId: clearRoom ? null : (selectedRoomId ?? this.selectedRoomId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ChatController extends StateNotifier<ChatState> {
  ChatController({required ChatRepository repository})
      : _repository = repository,
        super(
          ChatState(
            messages: [
              ChatMessageItem(
                id: 'welcome-msg',
                isUser: false,
                text:
                    'Xin chào! Tôi là Trợ lý AI SmartCampus (RAG + SOP). Bạn có thể hỏi tình trạng nhiệt độ/khói, lịch sử cảm biến hoặc quy trình xử lý sự cố phòng học.',
                timestamp: DateTime.now(),
              ),
            ],
          ),
        );

  final ChatRepository _repository;

  void selectRoomContext(String? roomId) {
    if (roomId == null || roomId.isEmpty) {
      state = state.copyWith(clearRoom: true);
    } else {
      state = state.copyWith(selectedRoomId: roomId);
    }
  }

  Future<void> askQuestion(String rawText) async {
    final question = rawText.trim();
    if (question.isEmpty || state.isSending) return;

    final userMsg = ChatMessageItem(
      id: 'usr-${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: question,
      timestamp: DateTime.now(),
      roomId: state.selectedRoomId,
    );

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isSending: true,
      clearError: true,
    );

    try {
      final res = await _repository.sendMessage(
        message: question,
        roomId: state.selectedRoomId,
      );

      final aiMsg = ChatMessageItem(
        id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text: res.reply,
        timestamp: DateTime.now(),
        roomId: res.roomId ?? state.selectedRoomId,
        suggestedAction: res.suggestedAction,
        suggestedParams: res.suggestedParams,
        evidence: res.evidence,
      );

      state = state.copyWith(
        messages: [...state.messages, aiMsg],
        isSending: false,
      );
    } catch (err) {
      state = state.copyWith(
        isSending: false,
        errorMessage: extractDioErrorMessage(err),
      );
    }
  }

  Future<String?> executeSuggestedAction(ChatMessageItem msg) async {
    final tool = msg.suggestedAction;
    if (tool == null || tool.isEmpty) return null;

    try {
      await _repository.directExecuteSuggestedTool(
        toolName: tool,
        roomId: msg.roomId ?? state.selectedRoomId,
        toolParams: msg.suggestedParams,
        reason: msg.text,
      );

      state = state.copyWith(
        messages: state.messages
            .map((m) => m.id == msg.id ? m.copyWith(actionExecuted: true) : m)
            .toList(),
      );
      return null;
    } catch (err) {
      return extractDioErrorMessage(err);
    }
  }
}

final chatControllerProvider =
    StateNotifierProvider<ChatController, ChatState>((ref) {
  return ChatController(repository: ref.watch(chatRepositoryProvider));
});
