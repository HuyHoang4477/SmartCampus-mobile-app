import 'package:flutter/material.dart';

class FsmModeStyle {
  const FsmModeStyle({
    required this.mode,
    required this.label,
    required this.foreground,
    required this.background,
    required this.icon,
  });

  final String mode;
  final String label;
  final Color foreground;
  final Color background;
  final IconData icon;

  static const List<String> allModes = [
    'SAVING',
    'SELF_STUDY',
    'LECTURE',
    'EXAM',
    'LOCK',
    'SUSPECTED',
    'EMERGENCY',
  ];

  static FsmModeStyle of(String rawMode) {
    final normalized = rawMode.trim().toUpperCase();
    switch (normalized) {
      case 'SAVING':
        return const FsmModeStyle(
          mode: 'SAVING',
          label: 'Tiết kiệm điện',
          foreground: Color(0xFF475569),
          background: Color(0xFFF1F5F9),
          icon: Icons.eco_outlined,
        );
      case 'SELF_STUDY':
        return const FsmModeStyle(
          mode: 'SELF_STUDY',
          label: 'Tự học',
          foreground: Color(0xFF047857),
          background: Color(0xFFD1FAE5),
          icon: Icons.menu_book_outlined,
        );
      case 'LECTURE':
        return const FsmModeStyle(
          mode: 'LECTURE',
          label: 'Giờ giảng dạy',
          foreground: Color(0xFF1D4ED8),
          background: Color(0xFFDBEAFE),
          icon: Icons.co_present_outlined,
        );
      case 'EXAM':
        return const FsmModeStyle(
          mode: 'EXAM',
          label: 'Phòng thi',
          foreground: Color(0xFFB45309),
          background: Color(0xFFFEF3C7),
          icon: Icons.assignment_late_outlined,
        );
      case 'LOCK':
        return const FsmModeStyle(
          mode: 'LOCK',
          label: 'Khóa an ninh',
          foreground: Color(0xFF334155),
          background: Color(0xFFE2E8F0),
          icon: Icons.lock_outline,
        );
      case 'SUSPECTED':
        return const FsmModeStyle(
          mode: 'SUSPECTED',
          label: 'Nghi ngờ sự cố',
          foreground: Color(0xFFC2410C),
          background: Color(0xFFFFEDD5),
          icon: Icons.warning_amber_rounded,
        );
      case 'EMERGENCY':
        return const FsmModeStyle(
          mode: 'EMERGENCY',
          label: 'Khẩn cấp / Báo cháy',
          foreground: Color(0xFFB91C1C),
          background: Color(0xFFFEE2E2),
          icon: Icons.local_fire_department_rounded,
        );
      default:
        return FsmModeStyle(
          mode: normalized.isEmpty ? 'SAVING' : normalized,
          label: normalized.isEmpty ? 'Tiết kiệm điện' : normalized,
          foreground: const Color(0xFF475569),
          background: const Color(0xFFF1F5F9),
          icon: Icons.meeting_room_outlined,
        );
    }
  }
}

class CampusTheme {
  static ThemeData light() {
    const seed = Color(0xFF1D4ED8);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      surface: const Color(0xFFF8FAFC),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: seed, width: 1.8),
        ),
      ),
    );
  }
}
