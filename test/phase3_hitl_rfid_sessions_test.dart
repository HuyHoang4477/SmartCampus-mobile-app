import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcampus_mobile/core/network/campus_ws_service.dart';
import 'package:smartcampus_mobile/core/storage/secure_storage_service.dart';
import 'package:smartcampus_mobile/features/auth/data/auth_repository.dart';
import 'package:smartcampus_mobile/features/auth/models/user_model.dart';
import 'package:smartcampus_mobile/features/hitl/data/hitl_repository.dart';
import 'package:smartcampus_mobile/features/hitl/models/recommendation_model.dart';
import 'package:smartcampus_mobile/features/rfid/data/rfid_repository.dart';
import 'package:smartcampus_mobile/features/rfid/models/rfid_models.dart';
import 'package:smartcampus_mobile/features/rooms/data/rooms_repository.dart';
import 'package:smartcampus_mobile/features/rooms/models/room_models.dart';
import 'package:smartcampus_mobile/features/sessions/data/sessions_repository.dart';
import 'package:smartcampus_mobile/features/sessions/models/session_models.dart';
import 'package:smartcampus_mobile/main.dart';

class _StubAuth extends AuthRepository {
  _StubAuth({required super.vault, required this.user}) : super(dio: Dio());
  final UserProfile user;
  @override
  Future<UserProfile> getMe() async => user;
}

class _StubRooms extends RoomsRepository {
  _StubRooms() : super(dio: Dio());
  @override
  Future<List<RoomModel>> getRooms() async => const [
        RoomModel(
          id: '11111111-1111-1111-1111-111111111111',
          name: 'Phòng 402',
          mode: 'LECTURE',
          occupancy: 20,
          doorLocked: false,
          fanOn: true,
        ),
      ];
  @override
  Future<List<RecentEventModel>> getRecentEvents({int limit = 10}) async =>
      const [];
  @override
  Future<List<DeviceModel>> getDevices({String? roomId}) async => const [];
}

class _StubHitl extends HitlRepository {
  _StubHitl() : super(dio: Dio());
  String? echoedPayloadHash;
  bool throw409Next = false;

  @override
  Future<List<RecommendationModel>> getRecommendations({
    String status = '',
  }) async =>
      [
        RecommendationModel.fromJson({
          'id': 'rec-001',
          'room_id': '11111111-1111-1111-1111-111111111111',
          'tool_name': 'set_fan',
          'tool_params': {
            'state': 'on',
            '_binding': {
              'payload_hash': 'sha256-bound-digest-123456',
              'expected_mode': 'LECTURE',
            },
          },
          'reason': 'Nhiệt độ phòng tăng lên 29.8°C khi có 32 sinh viên.',
          'confidence': 0.94,
          'urgency': 'high',
          'status': 'pending',
          'created_at': '2026-11-27T09:00:00Z',
        }),
      ];

  @override
  Future<bool> getHitlStatus() async => true;

  @override
  Future<RecommendationModel> executeRecommendation({
    required String recId,
    required String action,
    String? notes,
    String? payloadHash,
  }) async {
    echoedPayloadHash = payloadHash;
    if (throw409Next) {
      throw DioException(
        requestOptions: RequestOptions(path: '/api/recommendations/$recId/execute'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/recommendations/$recId/execute'),
          statusCode: 409,
          data: {
            'detail': {
              'code': 'APPROVAL_PAYLOAD_MISMATCH',
              'message': 'Payload changed',
            },
          },
        ),
      );
    }
    return RecommendationModel.fromJson({
      'id': recId,
      'tool_name': 'set_fan',
      'tool_params': const {'state': 'on'},
      'status': action == 'approve' ? 'approved' : 'rejected',
      'created_at': '2026-11-27T09:00:00Z',
    });
  }
}

class _StubRfid extends RfidRepository {
  _StubRfid() : super(dio: Dio());
  String? approvedFullName;

  @override
  Future<List<CardRegistrationRequestModel>> getRegistrationRequests({
    String? status,
  }) async =>
      [
        CardRegistrationRequestModel.fromJson({
          'request_id': 'req-rfid-1',
          'card_uid': 'RFID_8899_A1',
          'mac_address': '24:6F:28:AA:BB:CC',
          'status': 'pending',
          'created_at': '2026-11-27T09:10:00Z',
        }),
      ];

  @override
  Future<CardRegistrationRequestModel> approveCard({
    required String requestId,
    required String fullName,
    required String username,
    required String role,
  }) async {
    approvedFullName = fullName;
    return CardRegistrationRequestModel.fromJson({
      'request_id': requestId,
      'card_uid': 'RFID_8899_A1',
      'status': 'approved',
      'assigned_user_name': fullName,
    });
  }
}

class _StubSessions extends SessionsRepository {
  _StubSessions() : super(dio: Dio());
  bool closedCalled = false;

  @override
  Future<List<RoomSessionModel>> getSessions({
    String? roomId,
    bool activeOnly = false,
  }) async =>
      [
        RoomSessionModel.fromJson({
          'id': 'sess-101',
          'room_id': '11111111-1111-1111-1111-111111111111',
          'mode': 'LECTURE',
          'started_at': '2026-11-27T08:00:00Z',
          'checkin_deadline': '2026-11-27T08:15:00Z',
          'is_active': true,
        }),
      ];

  @override
  Future<List<AttendanceRecordModel>> getSessionAttendance(
    String sessionId,
  ) async =>
      [
        AttendanceRecordModel.fromJson({
          'id': 'att-1',
          'session_id': sessionId,
          'student_id': 'sv-uuid-0001',
          'rfid_uid': 'UID_SV_01',
          'checked_in_at': '2026-11-27T08:05:00Z',
          'is_late': false,
          'status': 'present',
        }),
        AttendanceRecordModel.fromJson({
          'id': 'att-2',
          'session_id': sessionId,
          'student_id': 'sv-uuid-0002',
          'rfid_uid': 'UID_SV_02',
          'checked_in_at': '2026-11-27T08:21:00Z',
          'is_late': true,
          'status': 'late',
        }),
      ];

  @override
  Future<RoomSessionModel> closeSession(String sessionId) async {
    closedCalled = true;
    return RoomSessionModel.fromJson({
      'id': sessionId,
      'room_id': '11111111-1111-1111-1111-111111111111',
      'mode': 'LECTURE',
      'started_at': '2026-11-27T08:00:00Z',
      'is_active': false,
    });
  }
}

void main() {
  group('Phase 3 — AI HITL Approval, Corridor RFID & Lecturer Sessions', () {
    testWidgets(
      'Admin approves HITL recommendation echoing payload_hash and approves Corridor RFID card',
      (tester) async {
        final vault = InMemoryTokenVault();
        await vault.writeToken('admin-jwt');
        const admin = UserProfile(
          id: 'u-admin',
          username: 'admin',
          email: 'admin@kma.edu.vn',
          fullName: 'Admin KMA',
          role: CampusRole.admin,
          isActive: true,
        );
        await vault.writeUserJson(admin.toJsonString());

        final stubHitl = _StubHitl();
        final stubRfid = _StubRfid();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenVaultProvider.overrideWithValue(vault),
              authRepositoryProvider
                  .overrideWithValue(_StubAuth(vault: vault, user: admin)),
              campusWsClientProvider.overrideWithValue(FakeCampusWsClient()),
              roomsRepositoryProvider.overrideWithValue(_StubRooms()),
              hitlRepositoryProvider.overrideWithValue(stubHitl),
              rfidRepositoryProvider.overrideWithValue(stubRfid),
              sessionsRepositoryProvider.overrideWithValue(_StubSessions()),
            ],
            child: const SmartCampusMobileApp(),
          ),
        );

        await tester.pumpAndSettle();

        // Switch to "Duyệt AI" tab
        await tester.tap(find.text('Duyệt AI'));
        await tester.pumpAndSettle();

        expect(find.text('set_fan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('rec_card_rec-001')));
        await tester.pumpAndSettle();

        // Approve recommendation -> must echo payload_hash from _binding
        await tester.tap(find.byKey(const Key('hitl_approve_button')));
        await tester.pumpAndSettle();
        expect(stubHitl.echoedPayloadHash, 'sha256-bound-digest-123456');

        // Switch to "Thẻ RFID" tab and approve pending card
        await tester.tap(find.text('Thẻ RFID'));
        await tester.pumpAndSettle();

        expect(find.text('RFID_8899_A1'), findsOneWidget);
        await tester.tap(find.byKey(const Key('rfid_open_approve_req-rfid-1')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('rfid_fullname_input')),
          'Lê Minh Khoa',
        );
        await tester.tap(find.byKey(const Key('rfid_confirm_approve_button')));
        await tester.pumpAndSettle();

        expect(stubRfid.approvedFullName, 'Lê Minh Khoa');
      },
    );

    testWidgets(
      'Lecturer views session attendance (present vs late) and closes active session',
      (tester) async {
        final vault = InMemoryTokenVault();
        await vault.writeToken('lec-jwt');
        const lecturer = UserProfile(
          id: 'u-lec',
          username: 'gv01',
          email: 'gv01@kma.edu.vn',
          fullName: 'Giảng viên A',
          role: CampusRole.lecturer,
          isActive: true,
        );
        await vault.writeUserJson(lecturer.toJsonString());

        final stubSessions = _StubSessions();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenVaultProvider.overrideWithValue(vault),
              authRepositoryProvider
                  .overrideWithValue(_StubAuth(vault: vault, user: lecturer)),
              campusWsClientProvider.overrideWithValue(FakeCampusWsClient()),
              roomsRepositoryProvider.overrideWithValue(_StubRooms()),
              hitlRepositoryProvider.overrideWithValue(_StubHitl()),
              rfidRepositoryProvider.overrideWithValue(_StubRfid()),
              sessionsRepositoryProvider.overrideWithValue(stubSessions),
            ],
            child: const SmartCampusMobileApp(),
          ),
        );

        await tester.pumpAndSettle();

        // Switch to "Ca học" tab
        await tester.tap(find.text('Ca học'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Phòng 402 · LECTURE'), findsOneWidget);

        // Open attendance bottom sheet
        await tester.tap(find.byKey(const Key('view_attendance_sess-101')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Tổng: 2 SV · Đúng giờ: 1 · Đi muộn: 1'),
          findsOneWidget,
        );

        // Dismiss bottom sheet & close session
        Navigator.of(tester.element(find.textContaining('Tổng: 2 SV'))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('close_session_sess-101')));
        await tester.pumpAndSettle();
        expect(stubSessions.closedCalled, isTrue);
      },
    );
  });
}
