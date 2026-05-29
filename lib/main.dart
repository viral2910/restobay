import 'package:flutter/material.dart';
import 'services/storage_service.dart';
import 'services/api_service.dart';
import 'screens/auth/login_screen.dart';
import 'main_shell.dart';
import 'utils/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageService.init();
  await ApiService.instance.restoreSession();
  runApp(const RestaurantApp());
}

class RestaurantApp extends StatelessWidget {
  const RestaurantApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = ApiService.instance.currentUser != null;
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.instance,
      builder: (_, mode, __) => MaterialApp(
        title: 'HungerFuel',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: isLoggedIn ? const MainShell() : const LoginScreen(),
      ),
    );
  }
}
