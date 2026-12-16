import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/main_layout.dart';
import 'screens/notification_router.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.initialize();
  await ThemeController.instance.load();
  if (FirebaseBootstrap.isInitialized) {
    NotificationService.instance
      ..onOpen = openNotificationTarget
      ..attach(AuthService());
  }
  runApp(const BookMeApp());
}

class BookMeApp extends StatelessWidget {
  const BookMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, mode, _) => MaterialApp(
        navigatorKey: navigatorKey,
        title: 'BookMe',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: mode,
        home: FirebaseBootstrap.isInitialized
            ? const AccountGate()
            : Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      FirebaseBootstrap.error ?? 'BookMe is unavailable.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class AccountGate extends StatelessWidget {
  const AccountGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final user = auth.currentUser;
        if (user != null) {
          if (auth.isAdmin) return AdminDashboardScreen(key: ValueKey(user.id));
          return MainLayout(key: ValueKey(user.id));
        }
        if (auth.isRestoring) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return const AuthScreen();
      },
    );
  }
}
