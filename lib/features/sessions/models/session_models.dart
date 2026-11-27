class RoomSessionModel {
  const RoomSessionModel({
    required this.id,
    required this.roomId,
    required this.mode,
    required this.startedAt,
    required this.isActive,
    this.lecturerId,
    this.checkinDeadline,
    this.endedAt,
  });

  final String id;
  final String roomId;
  final String? lecturerId;
  final String mode;
  final DateTime startedAt;
  final DateTime? checkinDeadline;
  final DateTime? endedAt;
  final bool isActive;

  factory RoomSessionModel.fromJson(Map<String, dynamic> json) {
    return RoomSessionModel(
      id: (json['id'] ?? '').toString(),
      roomId: (json['room_id'] ?? '').toString(),
      lecturerId: json['lecturer_id']?.toString(),
      mode: (json['mode'] ?? 'LECTURE').toString().toUpperCase(),
      startedAt: DateTime.tryParse((json['started_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
      checkinDeadline: json['checkin_deadline'] != null
          ? DateTime.tryParse(json['checkin_deadline'].toString())?.toLocal()
          : null,
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'].toString())?.toLocal()
          : null,
      isActive: json['is_active'] == true,
    );
  }
}

class AttendanceRecordModel {
  const AttendanceRecordModel({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.checkedInAt,
    required this.isLate,
    required this.status,
    this.rfidUid,
  });

  final String id;
  final String sessionId;
  final String studentId;
  final String? rfidUid;
  final DateTime checkedInAt;
  final bool isLate;
  final String status;

  factory AttendanceRecordModel.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordModel(
      id: (json['id'] ?? '').toString(),
      sessionId: (json['session_id'] ?? '').toString(),
      studentId: (json['student_id'] ?? '').toString(),
      rfidUid: json['rfid_uid']?.toString(),
      checkedInAt: DateTime.tryParse((json['checked_in_at'] ?? '').toString())
              ?.toLocal() ??
          DateTime.now(),
      isLate: json['is_late'] == true,
      status: (json['status'] ?? 'present').toString(),
    );
  }
}
