import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartcampus_mobile/core/config/app_config.dart';
import 'package:smartcampus_mobile/core/storage/secure_storage_service.dart';
import 'package:smartcampus_mobile/features/auth/data/auth_repository.dart';
import 'package:smartcampus_mobile/features/auth/models/user_model.dart';
import 'package:smartcampus_mobile/main.dart';

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository({required super.vault}) : super(dio: Dio());

  UserProfile? mockUserToReturn;

  @override
  Future<UserProfile> login({
    required String identifier,
    required String password,
  }) async {
    if (identifier.trim() == 'admin' && password == 'admin123456') {
      final profile = mockUserToReturn ??
          const UserProfile(
            id: '00000000-0000-0000-0000-000000000001',
            username: 'admin',
            email: 'admin@smartcampus.local',
            fullName: 'Quản trị viên KMA',
            role: CampusRole.admin,
            isActive: true,
          );
      await vaultHint.writeToken('jwt-test-token');
      await vaultHint.writeUserJson(profile.toJsonString());
      return profile;
    }
    throw const FormatException('Sai tên đăng nhập hoặc mật khẩu');
  }

  TokenVault get vaultHint => _vaultRef;
  late TokenVault _vaultRef;
}

void main() {
  group('Phase 1 — Pixel AVD Config, Keystore Vault & RBAC Auth', () {
    test('defaults to Pixel Emulator bridge 10.0.2.2:8001 instead of localhost', () {
      final endpoints = ServerEndpoints.fromApiUrl(kDefaultPixelEmulatorApiUrl);
      expect(endpoints.apiBaseUrl, 'http://10.0.2.2:8001');
      expect(endpoints.wsCampusUrl, 'ws://10.0.2.2:8001/ws/campus');
      expect(endpoints.apiBaseUrl.contains('localhost'), isFalse);

      final httpsDerived =
          ServerEndpoints.fromApiUrl('https://bms.kma.edu.vn/api/');
      expect(httpsDerived.apiBaseUrl, 'https://bms.kma.edu.vn');
      expect(httpsDerived.wsCampusUrl, 'wss://bms.kma.edu.vn/ws/campus');

      final wsWithJwt = endpoints.buildWsUriWithToken('jwt-abc');
      expect(wsWithJwt.toString(), 'ws://10.0.2.2:8001/ws/campus?token=jwt-abc');
    });

    test('enforces RBAC role capabilities across admin, lecturer, and student', () {
      expect(CampusRole.admin.canToggleAutopilot, isTrue);
      expect(CampusRole.admin.canControlRoom, isTrue);

      expect(CampusRole.lecturer.canToggleAutopilot, isFalse);
      expect(CampusRole.lecturer.canControlRoom, isTrue);
      expect(CampusRole.lecturer.canManageSessions, isTrue);

      expect(CampusRole.student.canControlRoom, isFalse);
      expect(CampusRole.student.canApproveHitl, isFalse);
      expect(CampusRole.student.canManageRfid, isFalse);
    });

    testWidgets(
      'requires explicit login (no demo auto-login), updates Server IP, and routes to RBAC shell',
      (tester) async {
        final vault = InMemoryTokenVault();
        final fakeRepo = FakeAuthRepository(vault: vault).._vaultRef = vault;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenVaultProvider.overrideWithValue(vault),
              authRepositoryProvider.overrideWithValue(fakeRepo),
            ],
            child: const SmartCampusMobileApp(),
          ),
        );

        await tester.pumpAndSettle();

        // Must land on LoginScreen with Pixel AVD 10.0.2.2:8001 displayed
        expect(find.text('SmartCampus BMS'), findsOneWidget);
        expect(find.textContaining('http://10.0.2.2:8001'), findsOneWidget);

        // Open Server IP sheet & switch to LAN IP
        await tester.tap(find.byKey(const Key('server_config_chip')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('server_url_input')),
          'http://192.168.1.55:8001',
        );
        await tester.tap(find.byKey(const Key('save_server_url_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('http://192.168.1.55:8001'), findsOneWidget);

        // Log in as Admin
        await tester.enterText(
          find.byKey(const Key('login_identifier_field')),
          'admin',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'admin123456',
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        // Routed to RBAC Shell with token saved in Keystore vault
        expect(await vault.readToken(), 'jwt-test-token');
        expect(find.textContaining('Quản trị viên KMA'), findsWidgets);
        expect(find.text('Duyệt AI'), findsOneWidget);
        expect(find.text('Thẻ RFID'), findsOneWidget);

        // Logout wipes Keystore and returns to LoginScreen
        await tester.tap(find.byKey(const Key('shell_logout_button')));
        await tester.pumpAndSettle();
        expect(await vault.readToken(), isNull);
        expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      },
    );
  });
}
