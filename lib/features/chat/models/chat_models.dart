class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.roomId,
    this.suggestedAction,
    this.suggestedParams = const {},
    this.evidence = const [],
    this.actionExecuted = false,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final String? roomId;
  final String? suggestedAction;
  final Map<String, dynamic> suggestedParams;
  final List<String> evidence;
  final bool actionExecuted;

  ChatMessageItem copyWith({bool? actionExecuted}) {
    return ChatMessageItem(
      id: id,
      isUser: isUser,
      text: text,
      timestamp: timestamp,
      roomId: roomId,
      suggestedAction: suggestedAction,
      suggestedParams: suggestedParams,
      evidence: evidence,
      actionExecuted: actionExecuted ?? this.actionExecuted,
    );
  }
}

class ChatApiReply {
  const ChatApiReply({
    required this.reply,
    this.roomId,
    this.suggestedAction,
    this.suggestedParams = const {},
    this.evidence = const [],
  });

  final String reply;
  final String? roomId;
  final String? suggestedAction;
  final Map<String, dynamic> suggestedParams;
  final List<String> evidence;

  factory ChatApiReply.fromJson(Map<String, dynamic> json) {
    final rawEv = json['evidence'];
    final evList = rawEv is List
        ? rawEv.map((e) => e.toString()).toList()
        : const <String>[];
    final rawParams = json['suggested_params'];
    final paramsMap = rawParams is Map<String, dynamic>
        ? rawParams
        : const <String, dynamic>{};

    final rawSuggested = json['suggested_action']?.toString();

    return ChatApiReply(
      reply: (json['reply'] ??
              json['response'] ??
              'Đã nhận phản hồi từ SmartCampus AI Agent.')
          .toString(),
      roomId: json['room_id']?.toString(),
      suggestedAction:
          (rawSuggested != null && rawSuggested.isNotEmpty) ? rawSuggested : null,
      suggestedParams: paramsMap,
      evidence: evList,
    );
  }
}
