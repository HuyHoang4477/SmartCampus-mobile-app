class CardRegistrationRequestModel {
  const CardRegistrationRequestModel({
    required this.requestId,
    required this.cardUid,
    required this.status,
    this.macAddress,
    this.roomId,
    this.assignedUserId,
    this.assignedUserName,
    this.note,
    this.createdAt,
  });

  final String requestId;
  final String cardUid;
  final String? macAddress;
  final String? roomId;
  final String status;
  final String? assignedUserId;
  final String? assignedUserName;
  final String? note;
  final DateTime? createdAt;

  bool get isPending => status.toLowerCase() == 'pending';

  factory CardRegistrationRequestModel.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['created_at']?.toString();
    return CardRegistrationRequestModel(
      requestId: (json['request_id'] ?? '').toString(),
      cardUid: (json['card_uid'] ?? '').toString(),
      macAddress: json['mac_address']?.toString(),
      roomId: json['room_id']?.toString(),
      status: (json['status'] ?? 'pending').toString().toLowerCase(),
      assignedUserId: json['assigned_user_id']?.toString(),
      assignedUserName: json['assigned_user_name']?.toString(),
      note: json['note']?.toString(),
      createdAt: rawCreated != null ? DateTime.tryParse(rawCreated)?.toLocal() : null,
    );
  }
}
