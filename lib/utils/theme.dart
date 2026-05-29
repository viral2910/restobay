import 'package:flutter/material.dart';
import '../services/storage_service.dart';

class AppTheme {
  static const Color primary = Color(0xFFEA6500);
  static const Color primaryDark = Color(0xFFCB5700);
  static const Color accent = Color(0xFF10B981);
  static const Color red = Color(0xFFEF4444);
  static const Color yellow = Color(0xFFF59E0B);
  static const Color blue = Color(0xFF3B82F6);
  static const Color purple = Color(0xFF8B5CF6);

  // These remain const — used in const widgets
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFE2E8F0);
  static const Color text1 = Color(0xFF0F172A);
  static const Color text2 = Color(0xFF475569);
  static const Color text3 = Color(0xFF94A3B8);

  // Dark equivalents
  static const Color surfaceDark = Color(0xFF1E1E2E);
  static const Color backgroundDark = Color(0xFF151521);
  static const Color borderDark = Color(0xFF2E2E45);
  static const Color text1Dark = Color(0xFFF1F5F9);
  static const Color text2Dark = Color(0xFF94A3B8);
  static const Color text3Dark = Color(0xFF64748B);

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: const ColorScheme.light(
          primary: primary,
          surface: surface,
          onSurface: text1,
          outline: border,
          secondary: accent,
          error: red,
        ),
        scaffoldBackgroundColor: background,
        fontFamily: 'SF Pro Display',
        appBarTheme: const AppBarTheme(
          backgroundColor: surface,
          foregroundColor: text1,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
              color: text1, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: border),
          ),
        ),
        dividerColor: border,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: background,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: border)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: border)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: primary, width: 2)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
      );
// Global adaptive colors — call anywhere without context
  Color appSurface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppTheme.surfaceDark
          : AppTheme.surface;

  Color appBackground(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppTheme.backgroundDark
          : AppTheme.background;

  Color appBorder(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppTheme.borderDark
          : AppTheme.border;

  Color appText1(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppTheme.text1Dark
          : AppTheme.text1;

  Color appText2(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppTheme.text2Dark
          : AppTheme.text2;

  Color appText3(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppTheme.text3Dark
          : AppTheme.text3;

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: primary,
          surface: surfaceDark,
          onSurface: text1Dark,
          outline: borderDark,
          secondary: accent,
          error: red,
        ),
        scaffoldBackgroundColor: backgroundDark,
        fontFamily: 'SF Pro Display',
        appBarTheme: const AppBarTheme(
          backgroundColor: surfaceDark,
          foregroundColor: text1Dark,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
              color: text1Dark, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        cardTheme: CardThemeData(
          color: surfaceDark,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: borderDark),
          ),
        ),
        dividerColor: borderDark,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: backgroundDark,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: borderDark)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: borderDark)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: primary, width: 2)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
      );

  static Color get orange => yellow;
  static Color get green => accent;
}

class ThemeNotifier extends ValueNotifier<ThemeMode> {
  static final ThemeNotifier instance = ThemeNotifier._();

  ThemeNotifier._() : super(ThemeMode.light) {
    _load();
  }

  void _load() {
    final saved = StorageService.getString('theme_mode');
    if (saved == 'dark') {
      value = ThemeMode.dark;
    } else {
      value = ThemeMode.light;
    }
  }

  void toggle() {
    value = value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    StorageService.setString(
        'theme_mode', value == ThemeMode.dark ? 'dark' : 'light');
  }
}

// ── Context extension — use these in screens instead of AppTheme.* ────────
extension AdaptiveTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get adaptiveSurface => isDark ? AppTheme.surfaceDark : AppTheme.surface;
  Color get adaptiveBackground =>
      isDark ? AppTheme.backgroundDark : AppTheme.background;
  Color get adaptiveBorder => isDark ? AppTheme.borderDark : AppTheme.border;
  Color get adaptiveText1 => isDark ? AppTheme.text1Dark : AppTheme.text1;
  Color get adaptiveText2 => isDark ? AppTheme.text2Dark : AppTheme.text2;
  Color get adaptiveText3 => isDark ? AppTheme.text3Dark : AppTheme.text3;
}

class AppColors {
  static Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'paid':
      case 'available':
      case 'active':
        return AppTheme.accent;
      case 'in_progress':
      case 'confirmed':
        return AppTheme.blue;
      case 'cancelled':
      case 'inactive':
        return AppTheme.red;
      case 'draft':
      case 'pending':
        return AppTheme.text3;
      case 'reserved':
        return AppTheme.yellow;
      case 'occupied':
        return AppTheme.red;
      case 'ready':
        return AppTheme.purple;
      default:
        return AppTheme.text3;
    }
  }

  static Color typeColor(String type) {
    switch (type.toLowerCase()) {
      case 'veg':
        return AppTheme.accent;
      case 'non_veg':
        return AppTheme.red;
      default:
        return AppTheme.text3;
    }
  }
}
