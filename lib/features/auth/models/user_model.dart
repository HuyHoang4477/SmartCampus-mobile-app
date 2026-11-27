import 'dart:convert';

enum CampusRole {
  admin,
  lecturer,
  student;

  static CampusRole fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'admin':
        return CampusRole.admin;
      case 'lecturer':
        return CampusRole.lecturer;
      default:
        return CampusRole.student;
    }
  }

  String get apiValue => name;

  String get vietnameseLabel {
    switch (this) {
      case CampusRole.admin:
        return 'Quản trị viên';
      case CampusRole.lecturer:
        return 'Giảng viên';
      case CampusRole.student:
        return 'Sinh viên';
    }
  }

  bool get canControlRoom =>
      this == CampusRole.admin || this == CampusRole.lecturer;

  bool get canApproveHitl =>
      this == CampusRole.admin || this == CampusRole.lecturer;

  bool get canToggleAutopilot => this == CampusRole.admin;

  bool get canManageRfid =>
      this == CampusRole.admin || this == CampusRole.lecturer;

  bool get canManageSessions =>
      this == CampusRole.admin || this == CampusRole.lecturer;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    required this.isActive,
    this.fullName,
    this.isLocked = false,
    this.avatarUrl,
  });

  final String id;
  final String username;
  final String email;
  final String? fullName;
  final CampusRole role;
  final bool isActive;
  final bool isLocked;
  final String? avatarUrl;

  String get displayName =>
      (fullName != null && fullName!.trim().isNotEmpty) ? fullName! : username;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      fullName: json['full_name']?.toString(),
      role: CampusRole.fromString(json['role']?.toString()),
      isActive: json['is_active'] != false,
      isLocked: json['is_locked'] == true,
      avatarUrl: json['avatar_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'full_name': fullName,
        'role': role.apiValue,
        'is_active': isActive,
        'is_locked': isLocked,
        'avatar_url': avatarUrl,
      };

  String toJsonString() => jsonEncode(toJson());

  static UserProfile? tryParseJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return UserProfile.fromJson(map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    this.tokenType = 'bearer',
  });

  final String accessToken;
  final String tokenType;

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: (json['access_token'] ?? '').toString(),
      tokenType: (json['token_type'] ?? 'bearer').toString(),
    );
  }
}
