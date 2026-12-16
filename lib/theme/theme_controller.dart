import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Light / Dark / System choice, remembered on the device.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);
  static final instance = ThemeController._();

  static const _key = 'bookme.themeMode';

  Future<void> load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      value = ThemeMode.values.firstWhere(
        (mode) => mode.name == saved,
        orElse: () => ThemeMode.system,
      );
    } on Object {
      value = ThemeMode.system;
    }
  }

  Future<void> select(ThemeMode mode) async {
    value = mode;
    try {
      await (await SharedPreferences.getInstance()).setString(_key, mode.name);
    } on Object {
      // The choice still applies for this session.
    }
  }
}
