import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/chat/presentation/ai_chat_screen.dart';
import '../../features/hitl/presentation/hitl_center_screen.dart';
import '../../features/hitl/providers/hitl_provider.dart';
import '../../features/rfid/presentation/corridor_rfid_screen.dart';
import '../../features/rfid/providers/rfid_provider.dart';
import '../../features/rooms/presentation/room_detail_screen.dart';
import '../../features/rooms/presentation/rooms_dashboard_screen.dart';
import '../../features/sessions/presentation/sessions_screen.dart';
import '../../features/system/system_profile_screen.dart';
import '../widgets/emergency_alert_listener.dart';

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
        path: '/sessions-manage',
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('Quản lý Ca học & Điểm danh')),
          body: const SessionsScreen(),
        ),
      ),
      GoRoute(
        path: '/rfid-manage',
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('Duyệt Thẻ RFID Hành lang')),
          body: const CorridorRfidScreen(),
        ),
      ),
      GoRoute(
        path: '/rooms',
        builder: (context, state) => const MainShellScreen(),
        routes: [
          GoRoute(
            path: ':roomId',
            builder: (context, state) => RoomDetailScreen(
              roomId: state.pathParameters['roomId'] ?? '',
            ),
          ),
        ],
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

/// RBAC-adaptive Material 3 Navigation Shell.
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
    final user = authState.user;

    if (user == null) {
      return const SizedBox.shrink();
    }

    final pendingHitl = ref.watch(hitlControllerProvider).pendingCount;
    final pendingRfid = ref.watch(rfidControllerProvider).pendingCount;

    final tabs = _buildTabsForRole(user.role);
    final safeIdx = _selectedIndex >= tabs.length ? 0 : _selectedIndex;
    final currentTab = tabs[safeIdx];

    return EmergencyAlertListener(
      child: Scaffold(
        appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              currentTab.label,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              '${user.displayName} · ${user.role.vietnameseLabel}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          if (user.role == CampusRole.admin)
            IconButton(
              tooltip: 'Quản lý Ca học & Điểm danh',
              onPressed: () => context.push('/sessions-manage'),
              icon: const Icon(Icons.fact_check_outlined),
            ),
          if (user.role == CampusRole.lecturer)
            IconButton(
              tooltip: 'Duyệt Thẻ RFID Hành lang',
              onPressed: () => context.push('/rfid-manage'),
              icon: Badge(
                isLabelVisible: pendingRfid > 0,
                label: Text('$pendingRfid'),
                child: const Icon(Icons.credit_card_outlined),
              ),
            ),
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
      body: _buildTabBody(currentTab.id),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIdx,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: _badgeWrap(t.id, Icon(t.icon), pendingHitl, pendingRfid),
              label: t.label,
            ),
        ],
      ),
      ),
    );
  }

  Widget _badgeWrap(
    String tabId,
    Widget icon,
    int pendingHitl,
    int pendingRfid,
  ) {
    if (tabId == 'hitl' && pendingHitl > 0) {
      return Badge(label: Text('$pendingHitl'), child: icon);
    }
    if (tabId == 'rfid' && pendingRfid > 0) {
      return Badge(label: Text('$pendingRfid'), child: icon);
    }
    return icon;
  }

  Widget _buildTabBody(String tabId) {
    switch (tabId) {
      case 'rooms':
        return const RoomsDashboardScreen();
      case 'hitl':
        return const HitlCenterScreen();
      case 'rfid':
        return const CorridorRfidScreen();
      case 'sessions':
        return const SessionsScreen();
      case 'chat':
        return const AiChatScreen();
      default:
        return const SystemProfileScreen();
    }
  }

  List<({String id, String label, IconData icon})> _buildTabsForRole(
    CampusRole role,
  ) {
    switch (role) {
      case CampusRole.admin:
        return const [
          (
            id: 'rooms',
            label: 'Phòng học',
            icon: Icons.meeting_room_outlined,
          ),
          (id: 'hitl', label: 'Duyệt AI', icon: Icons.bolt_outlined),
          (id: 'rfid', label: 'Thẻ RFID', icon: Icons.credit_card_outlined),
          (id: 'chat', label: 'Trợ lý AI', icon: Icons.smart_toy_outlined),
          (id: 'system', label: 'Hệ thống', icon: Icons.settings_outlined),
        ];
      case CampusRole.lecturer:
        return const [
          (
            id: 'rooms',
            label: 'Phòng học',
            icon: Icons.meeting_room_outlined,
          ),
          (id: 'sessions', label: 'Ca học', icon: Icons.fact_check_outlined),
          (id: 'hitl', label: 'Duyệt AI', icon: Icons.bolt_outlined),
          (id: 'chat', label: 'Trợ lý AI', icon: Icons.smart_toy_outlined),
          (id: 'system', label: 'Hồ sơ', icon: Icons.person_outline),
        ];
      case CampusRole.student:
        return const [
          (
            id: 'rooms',
            label: 'Phòng học',
            icon: Icons.meeting_room_outlined,
          ),
          (id: 'chat', label: 'Trợ lý AI', icon: Icons.smart_toy_outlined),
          (id: 'system', label: 'Hồ sơ', icon: Icons.person_outline),
        ];
    }
  }
}
