import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcampus_mobile/core/network/campus_ws_service.dart';
import 'package:smartcampus_mobile/core/storage/secure_storage_service.dart';
import 'package:smartcampus_mobile/features/auth/data/auth_repository.dart';
import 'package:smartcampus_mobile/features/auth/models/user_model.dart';
import 'package:smartcampus_mobile/features/rooms/data/rooms_repository.dart';
import 'package:smartcampus_mobile/features/rooms/models/room_models.dart';
import 'package:smartcampus_mobile/main.dart';

class _StubAuthRepo extends AuthRepository {
  _StubAuthRepo({required super.vault, required this.user}) : super(dio: Dio());

  final UserProfile user;

  @override
  Future<UserProfile> getMe() async => user;
}

class _StubRoomsRepo extends RoomsRepository {
  _StubRoomsRepo(this.initialRooms) : super(dio: Dio());

  final List<RoomModel> initialRooms;
  bool lastFanValue = false;
  String? lastUpdatedMode;

  @override
  Future<List<RoomModel>> getRooms() async => List.of(initialRooms);

  @override
  Future<List<RecentEventModel>> getRecentEvents({int limit = 10}) async =>
      const [
        RecentEventModel(
          id: 'evt-1',
          eventId: 'EVT-402',
          title: 'Chuyển chế độ: Phòng 402 -> LECTURE',
          description: 'Số người hiện tại: 28 · Nhiệt độ: 26.5°C',
          time: '09:15',
          tone: 'green',
          type: 'room_state',
        ),
      ];

  @override
  Future<List<DeviceModel>> getDevices({String? roomId}) async => const [
        DeviceModel(
          id: 'dev-1',
          macAddress: '24:6F:28:AA:BB:01',
          name: 'ESP32 Room 402',
          status: 'online',
        ),
      ];

  @override
  Future<RoomTelemetryStats?> getRoomTelemetryStats(String roomId) async =>
      const RoomTelemetryStats(
        roomId: '11111111-1111-1111-1111-111111111111',
        temperature:
            MetricStatSummary(min: 24.5, max: 28.0, avg: 26.2, latest: 26.5),
        humidity:
            MetricStatSummary(min: 52.0, max: 66.0, avg: 58.0, latest: 59.0),
        smoke: MetricStatSummary(
          min: 100.0,
          max: 140.0,
          avg: 118.0,
          latest: 120.0,
        ),
        co2: MetricStatSummary(
          min: 420.0,
          max: 760.0,
          avg: 590.0,
          latest: 610.0,
        ),
        totalIn: 30,
        totalOut: 2,
        currentOccupancy: 28,
        fsmHistory: [
          FsmTimelineItem(time: '09:00', text: 'Chuyển SAVING -> LECTURE'),
        ],
      );

  @override
  Future<bool> toggleRoomFan(String roomId, bool fanOn) async {
    lastFanValue = fanOn;
    return fanOn;
  }

  @override
  Future<RoomModel> updateRoomMode(String roomId, String mode) async {
    lastUpdatedMode = mode;
    final found = initialRooms.firstWhere((r) => r.id == roomId);
    return found.copyWith(mode: mode);
  }
}

void main() {
  const sampleRoom = RoomModel(
    id: '11111111-1111-1111-1111-111111111111',
    name: 'Phòng Học 402',
    building: 'A',
    floor: 4,
    capacity: 40,
    mode: 'LECTURE',
    temperature: 26.5,
    humidity: 59,
    co2: 610,
    occupancy: 28,
    doorLocked: false,
    fanOn: false,
  );

  group('Phase 2 — Realtime Rooms, WS Patch & RBAC Actuator Controls', () {
    test('RoomModel.applyRealtimePatch updates telemetry, occupancy IN/OUT, and FSM mode', () {
      final patchedEnv = sampleRoom.applyRealtimePatch({
        'type': 'telemetry_environment',
        'room_id': '11111111',
        'data': {
          'temperature': 29.4,
          'humidity': 65,
          'co2': 820,
          'occupancy_type': 'IN',
          'command_type': 'fan',
          'command_value': 'on',
        },
      });
      expect(patchedEnv.temperature, 29.4);
      expect(patchedEnv.co2, 820);
      expect(patchedEnv.occupancy, 29);
      expect(patchedEnv.fanOn, isTrue);

      final patchedEmergency = patchedEnv.applyRealtimePatch({
        'type': 'room_mode_changed',
        'room_id': '11111111-1111-1111-1111-111111111111',
        'mode': 'EMERGENCY',
        'door_locked': false,
        'fan_on': false,
      });
      expect(patchedEmergency.mode, 'EMERGENCY');
      expect(patchedEmergency.isWarning, isTrue);
      expect(patchedEmergency.fanOn, isFalse);
    });

    testWidgets(
      'syncs realtime WebSocket room_mode_changed on Dashboard and allows Lecturer actuator control',
      (tester) async {
        final vault = InMemoryTokenVault();
        await vault.writeToken('lecturer-jwt');
        const lecturer = UserProfile(
          id: 'u-lec',
          username: 'gv01',
          email: 'gv01@kma.edu.vn',
          fullName: 'TS. Nguyễn Văn A',
          role: CampusRole.lecturer,
          isActive: true,
        );
        await vault.writeUserJson(lecturer.toJsonString());

        final fakeWs = FakeCampusWsClient();
        final roomsRepo = _StubRoomsRepo([sampleRoom]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenVaultProvider.overrideWithValue(vault),
              authRepositoryProvider.overrideWithValue(
                _StubAuthRepo(vault: vault, user: lecturer),
              ),
              campusWsClientProvider.overrideWithValue(fakeWs),
              roomsRepositoryProvider.overrideWithValue(roomsRepo),
            ],
            child: const SmartCampusMobileApp(),
          ),
        );

        await tester.pumpAndSettle();

        // Dashboard shows Room 402 in LECTURE mode
        expect(find.text('Phòng Học 402'), findsOneWidget);
        expect(find.text('LECTURE'), findsWidgets);

        // Push realtime WebSocket transition -> SUSPECTED
        fakeWs.emitServerMessage({
          'type': 'room_mode_changed',
          'room_id': sampleRoom.id,
          'mode': 'SUSPECTED',
        });
        await tester.pumpAndSettle();
        expect(find.text('SUSPECTED'), findsWidgets);

        // Open Room Detail Screen
        await tester.tap(find.byKey(Key('room_card_${sampleRoom.id}')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('student_readonly_banner')), findsNothing);
        await tester.tap(find.byKey(const Key('fan_switch_tile')));
        await tester.pumpAndSettle();
        expect(roomsRepo.lastFanValue, isTrue);
      },
    );

    testWidgets(
      'enforces Student read-only mode on RoomDetailScreen (disables actuators)',
      (tester) async {
        final vault = InMemoryTokenVault();
        await vault.writeToken('student-jwt');
        const student = UserProfile(
          id: 'u-sv',
          username: 'sv01',
          email: 'sv01@kma.edu.vn',
          fullName: 'Sinh Viên B',
          role: CampusRole.student,
          isActive: true,
        );
        await vault.writeUserJson(student.toJsonString());

        final fakeWs = FakeCampusWsClient();
        final roomsRepo = _StubRoomsRepo([sampleRoom]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenVaultProvider.overrideWithValue(vault),
              authRepositoryProvider.overrideWithValue(
                _StubAuthRepo(vault: vault, user: student),
              ),
              campusWsClientProvider.overrideWithValue(fakeWs),
              roomsRepositoryProvider.overrideWithValue(roomsRepo),
            ],
            child: const SmartCampusMobileApp(),
          ),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byKey(Key('room_card_${sampleRoom.id}')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('student_readonly_banner')), findsOneWidget);
        final fanTile = tester.widget<SwitchListTile>(
          find.byKey(const Key('fan_switch_tile')),
        );
        expect(fanTile.onChanged, isNull);
      },
    );
  });
}
