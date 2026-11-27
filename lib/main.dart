import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

class _SmartCampusMobileAppState extends ConsumerState<SmartCampusMobileApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(authControllerProvider.notifier).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'SmartCampus BMS',
      debugShowCheckedModeBanner: false,
      theme: CampusTheme.light(),
      routerConfig: router,
    );
  }
}
