import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/network/campus_ws_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/campus_theme.dart';
import 'features/auth/providers/auth_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: SmartCampusMobileApp(),
    ),
  );
}

class SmartCampusMobileApp extends ConsumerStatefulWidget {
  const SmartCampusMobileApp({super.key});

  @override
  ConsumerState<SmartCampusMobileApp> createState() =>
      _SmartCampusMobileAppState();
}

class _SmartCampusMobileAppState extends ConsumerState<SmartCampusMobileApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      ref.read(authControllerProvider.notifier).initialize();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(authControllerProvider).isAuthenticated) {
      ref.read(campusWsClientProvider).onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ensure WS lifecycle listener stays active while app is mounted
    ref.watch(campusWsClientProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'SmartCampus BMS',
      debugShowCheckedModeBanner: false,
      theme: CampusTheme.light(),
      routerConfig: router,
    );
  }
}
