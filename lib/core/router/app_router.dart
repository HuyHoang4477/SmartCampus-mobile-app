import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../config/app_config.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ref.watch(routerRefreshNotifierProvider);

  return GoRouter(
    initialLocation: '/rooms',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.initializing) {
        return location == '/splash' ? null : '/splash';
      }

      final isAuthPage = location == '/login' || location == '/signup';
      if (!authState.isAuthenticated) {
        return isAuthPage ? null : '/login';
      }

      if (isAuthPage || location == '/splash') {
        return '/rooms';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _BootSplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: '/rooms',
        builder: (context, state) => const MainShellScreen(),
      ),
    ],
  );
});

class _BootSplashScreen extends StatelessWidget {
  const _BootSplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0F172A),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Đang khởi tạo phiên bảo mật Keystore...',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

/// RBAC-adaptive Material 3 Navigation Shell (expanded in Phases 2-4 with full feature screens).
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final endpoints = ref.watch(serverConfigProvider);
    final user = authState.user;

    if (user == null) {
      return const SizedBox.shrink();
    }

    final tabs = _buildTabsForRole(user.role);
    final safeIdx = _selectedIndex >= tabs.length ? 0 : _selectedIndex;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tabs[safeIdx].label,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              '${user.displayName} · ${user.role.vietnameseLabel}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('shell_logout_button'),
            tooltip: 'Đăng xuất & Xóa Keystore',
            onPressed: () {
              ref.read(authControllerProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(tabs[safeIdx].icon, color: const Color(0xFF1D4ED8)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Xin chào, ${user.displayName}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(user.role.vietnameseLabel),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('REST Endpoint: ${endpoints.apiBaseUrl}'),
                Text('WS Tunnel: ${endpoints.wsCampusUrl}'),
                const SizedBox(height: 8),
                Text(
                  user.role.canControlRoom
                      ? 'Quyền hạn: Được phép điều khiển FSM phòng, quạt và khóa cửa.'
                      : 'Quyền hạn Sinh viên: Chế độ chỉ đọc trạng thái phòng học.',
                  style: const TextStyle(color: Color(0xFF475569)),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIdx,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: [
          for (final t in tabs)
            NavigationDestination(icon: Icon(t.icon), label: t.label),
        ],
      ),
    );
  }

  List<({String label, IconData icon})> _buildTabsForRole(CampusRole role) {
    switch (role) {
      case CampusRole.admin:
        return const [
          (label: 'Phòng học', icon: Icons.meeting_room_outlined),
          (label: 'Duyệt AI', icon: Icons.bolt_outlined),
          (label: 'Thẻ RFID', icon: Icons.credit_card_outlined),
          (label: 'Trợ lý AI', icon: Icons.smart_toy_outlined),
          (label: 'Hệ thống', icon: Icons.settings_outlined),
        ];
      case CampusRole.lecturer:
        return const [
          (label: 'Phòng học', icon: Icons.meeting_room_outlined),
          (label: 'Ca học', icon: Icons.fact_check_outlined),
          (label: 'Duyệt AI', icon: Icons.bolt_outlined),
          (label: 'Trợ lý AI', icon: Icons.smart_toy_outlined),
          (label: 'Hồ sơ', icon: Icons.person_outline),
        ];
      case CampusRole.student:
        return const [
          (label: 'Phòng học', icon: Icons.meeting_room_outlined),
          (label: 'Trợ lý AI', icon: Icons.smart_toy_outlined),
          (label: 'Hồ sơ', icon: Icons.person_outline),
        ];
    }
  }
}
