class RecommendationModel {
  const RecommendationModel({
    required this.id,
    required this.toolName,
    required this.toolParams,
    required this.status,
    required this.createdAt,
    this.eventId,
    this.roomId,
    this.reason,
    this.confidence,
    this.urgency,
    this.reviewNotes,
    this.payloadHash,
    this.expectedMode,
  });

  final String id;
  final String? eventId;
  final String? roomId;
  final String toolName;
  final Map<String, dynamic> toolParams;
  final String? reason;
  final double? confidence;
  final String? urgency;
  final String status;
  final String? reviewNotes;
  final DateTime createdAt;
  final String? payloadHash;
  final String? expectedMode;

  bool get isPending => status.toLowerCase() == 'pending';

  bool get isHighPriority {
    final u = (urgency ?? '').toLowerCase();
    return u == 'critical' || u == 'high';
  }

  /// Strips internal `_binding` metadata for clean UI display.
  Map<String, dynamic> get visibleParams {
    final copy = <String, dynamic>{};
    for (final entry in toolParams.entries) {
      if (entry.key != '_binding') {
        copy[entry.key] = entry.value;
      }
    }
    return copy;
  }

  factory RecommendationModel.fromJson(Map<String, dynamic> json) {
    final rawParams = json['tool_params'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json['tool_params'] as Map<String, dynamic>)
        : <String, dynamic>{};

    final bindingMap = rawParams['_binding'] is Map<String, dynamic>
        ? rawParams['_binding'] as Map<String, dynamic>
        : null;

    final resolvedHash = (json['payload_hash'] ?? bindingMap?['payload_hash'])
        ?.toString();
    final resolvedExpectedMode =
        (json['expected_mode'] ?? bindingMap?['expected_mode'])?.toString();

    DateTime parsedTime = DateTime.now();
    final rawCreated = json['created_at']?.toString();
    if (rawCreated != null && rawCreated.isNotEmpty) {
      parsedTime = DateTime.tryParse(rawCreated)?.toLocal() ?? parsedTime;
    }

    double? conf;
    final rawConf = json['confidence'];
    if (rawConf is num) {
      conf = rawConf.toDouble();
    } else if (rawConf != null) {
      conf = double.tryParse(rawConf.toString());
    }

    return RecommendationModel(
      id: (json['id'] ?? json['recommendation_id'] ?? '').toString(),
      eventId: json['event_id']?.toString(),
      roomId: json['room_id']?.toString(),
      toolName: (json['tool_name'] ?? 'unknown_tool').toString(),
      toolParams: rawParams,
      reason: json['reason']?.toString(),
      confidence: conf,
      urgency: json['urgency']?.toString(),
      status: (json['status'] ?? 'pending').toString().toLowerCase(),
      reviewNotes: json['review_notes']?.toString(),
      createdAt: parsedTime,
      payloadHash:
          (resolvedHash != null && resolvedHash.isNotEmpty) ? resolvedHash : null,
      expectedMode: resolvedExpectedMode,
    );
  }

  RecommendationModel copyWith({
    String? status,
    String? reviewNotes,
  }) {
    return RecommendationModel(
      id: id,
      eventId: eventId,
      roomId: roomId,
      toolName: toolName,
      toolParams: toolParams,
      reason: reason,
      confidence: confidence,
      urgency: urgency,
      status: status ?? this.status,
      reviewNotes: reviewNotes ?? this.reviewNotes,
      createdAt: createdAt,
      payloadHash: payloadHash,
      expectedMode: expectedMode,
    );
  }
}
