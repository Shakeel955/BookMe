import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/onboarding/splash_screen.dart';

void main() {
  runApp(const BookMeApp());
}

class BookMeApp extends StatelessWidget {
  const BookMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BookMe',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
