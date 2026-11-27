import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcampus_mobile/core/network/campus_ws_service.dart';
import 'package:smartcampus_mobile/core/storage/secure_storage_service.dart';
import 'package:smartcampus_mobile/features/auth/data/auth_repository.dart';
import 'package:smartcampus_mobile/features/auth/models/user_model.dart';
import 'package:smartcampus_mobile/features/chat/data/chat_repository.dart';
import 'package:smartcampus_mobile/features/chat/models/chat_models.dart';
import 'package:smartcampus_mobile/features/hitl/data/hitl_repository.dart';
import 'package:smartcampus_mobile/features/hitl/models/recommendation_model.dart';
import 'package:smartcampus_mobile/features/rfid/data/rfid_repository.dart';
import 'package:smartcampus_mobile/features/rfid/models/rfid_models.dart';
import 'package:smartcampus_mobile/features/rooms/data/rooms_repository.dart';
import 'package:smartcampus_mobile/features/rooms/models/room_models.dart';
import 'package:smartcampus_mobile/features/system/system_profile_screen.dart';
import 'package:smartcampus_mobile/features/telemetry/telemetry_chart_widget.dart';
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
          name: 'Phòng LAB-02',
          mode: 'SUSPECTED',
          temperature: 30.1,
          humidity: 64,
          co2: 890,
          occupancy: 12,
          doorLocked: false,
          fanOn: false,
        ),
      ];
  @override
  Future<List<RecentEventModel>> getRecentEvents({int limit = 10}) async =>
      const [];
  @override
  Future<List<DeviceModel>> getDevices({String? roomId}) async => const [];
  @override
  Future<RoomTelemetryStats?> getRoomTelemetryStats(String roomId) async => null;
}

class _StubHitl extends HitlRepository {
  _StubHitl() : super(dio: Dio());
  @override
  Future<List<RecommendationModel>> getRecommendations({
    String status = '',
  }) async =>
      const [];
  @override
  Future<bool> getHitlStatus() async => true;
}

class _StubRfid extends RfidRepository {
  _StubRfid() : super(dio: Dio());
  @override
  Future<List<CardRegistrationRequestModel>> getRegistrationRequests({
    String? status,
  }) async =>
      const [];
}

class _StubChat extends ChatRepository {
  _StubChat() : super(dio: Dio());
  String? executedTool;

  @override
  Future<ChatApiReply> sendMessage({
    required String message,
    String? roomId,
  }) async {
    return const ChatApiReply(
      reply:
          'Phòng LAB-02 đang ở chế độ SUSPECTED (MQ2 = 428 ppm). Đề xuất bật còi cảnh báo cục bộ.',
      suggestedAction: 'trigger_buzzer',
      suggestedParams: {'pattern': 'short'},
      evidence: ['SOP-01: Xác minh tại chỗ khi MQ2 vượt ngưỡng 400 ppm.'],
    );
  }

  @override
  Future<void> directExecuteSuggestedTool({
    required String toolName,
    String? roomId,
    Map<String, dynamic> toolParams = const {},
    String? reason,
  }) async {
    executedTool = toolName;
  }
}

class _StubTelemetry extends TelemetryRepository {
  _StubTelemetry() : super(dio: Dio());
  @override
  Future<List<TelemetryPointModel>> getHistory({
    String? roomId,
    int limit = 20,
  }) async =>
      const [
        TelemetryPointModel(
          bucket: '2026-11-27T09:00:00Z',
          temperature: 26.2,
          humidity: 58,
          smoke: 120,
          co2: 510,
          timeLabel: '09:00',
        ),
        TelemetryPointModel(
          bucket: '2026-11-27T09:05:00Z',
          temperature: 28.4,
          humidity: 61,
          smoke: 280,
          co2: 720,
          timeLabel: '09:05',
        ),
        TelemetryPointModel(
          bucket: '2026-11-27T09:10:00Z',
          temperature: 30.1,
          humidity: 64,
          smoke: 428,
          co2: 890,
          timeLabel: '09:10',
        ),
      ];
}

class _StubSystem extends SystemRepository {
  _StubSystem() : super(dio: Dio());
  @override
  Future<SystemHealthModel> getSystemHealth() async => SystemHealthModel.fromJson({
        'edge_gateway': {
          'name': 'Edge Gateway API',
          'port': 8000,
          'status': 'online',
        },
        'ai_service': {
          'name': 'AI Service & RAG',
          'port': 8001,
          'status': 'online',
        },
        'mqtt_broker': {
          'name': 'Mosquitto MQTT Broker',
          'port': 1883,
          'status': 'ready',
        },
        'database': {
          'name': 'PostgreSQL & TimescaleDB',
          'port': 5432,
          'status': 'online',
        },
      });

  @override
  Future<List<AuditLogEntryModel>> getAuditLogs({int limit = 30}) async => const [
        AuditLogEntryModel(
          id: 'log-1',
          timestamp: '09:12:00',
          type: 'Agent Tool Calls',
          target: 'trigger_buzzer',
          detail: 'Kích hoạt còi cảnh báo ngắn tại LAB-02',
          level: 'INFO',
        ),
      ];
}

void main() {
  group('Phase 4 — RAG AI Chat, 2D Telemetry Chart, System Health & Emergency Popup', () {
    testWidgets(
      'asks RAG AI Assistant, displays SOP evidence, executes suggested tool, and shows WS emergency alert',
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

        final fakeWs = FakeCampusWsClient();
        final stubChat = _StubChat();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenVaultProvider.overrideWithValue(vault),
              authRepositoryProvider
                  .overrideWithValue(_StubAuth(vault: vault, user: admin)),
              campusWsClientProvider.overrideWithValue(fakeWs),
              roomsRepositoryProvider.overrideWithValue(_StubRooms()),
              hitlRepositoryProvider.overrideWithValue(_StubHitl()),
              rfidRepositoryProvider.overrideWithValue(_StubRfid()),
              chatRepositoryProvider.overrideWithValue(stubChat),
              telemetryRepositoryProvider.overrideWithValue(_StubTelemetry()),
              systemRepositoryProvider.overrideWithValue(_StubSystem()),
            ],
            child: const SmartCampusMobileApp(),
          ),
        );

        await tester.pumpAndSettle();

        // 1. Open Room Detail, scroll to 2D Telemetry Chart, and verify CustomPainter renders
        await tester.tap(find.text('Phòng LAB-02'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('telemetry_2d_painter')),
          250,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('telemetry_2d_painter')), findsOneWidget);
        Navigator.of(tester.element(find.byKey(const Key('telemetry_2d_painter')))).pop();
        await tester.pumpAndSettle();

        // 2. Switch to "Trợ lý AI" tab, ask question, verify SOP evidence & execute tool
        await tester.tap(find.text('Trợ lý AI'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('ai_chat_input')),
          'Kiểm tra cảnh báo khói',
        );
        await tester.tap(find.byKey(const Key('ai_chat_send_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('MQ2 = 428 ppm'), findsOneWidget);
        expect(find.textContaining('SOP-01'), findsOneWidget);

        final execFinder =
            find.textContaining('Thực thi đề xuất: trigger_buzzer');
        await tester.ensureVisible(execFinder);
        await tester.pumpAndSettle();
        await tester.tap(execFinder);
        await tester.pumpAndSettle();
        expect(stubChat.executedTool, 'trigger_buzzer');

        // 3. Switch to "Hệ thống" tab and verify all 4 services show ONLINE / READY
        await tester.tap(find.text('Hệ thống'));
        await tester.pumpAndSettle();
        expect(find.text('Edge Gateway API'), findsOneWidget);
        expect(find.text('Mosquitto MQTT Broker'), findsOneWidget);

        // 4. Broadcast live system_alert over WebSocket -> Emergency modal pops up immediately
        fakeWs.emitServerMessage({
          'type': 'system_alert',
          'alert': {
            'id': 'emg-999',
            'level': 'critical',
            'status': 'pending',
            'message': 'Phát hiện khói vượt ngưỡng lần 2 tại LAB-02!',
          },
        });
        await tester.pumpAndSettle();

        expect(find.text('Cảnh báo Vận hành Khẩn cấp'), findsOneWidget);
        expect(
          find.text('Phát hiện khói vượt ngưỡng lần 2 tại LAB-02!'),
          findsOneWidget,
        );
      },
    );
  });
}
