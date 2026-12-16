import 'package:flutter/material.dart';

/// Type scale. Colours are applied by the theme, not here.
class AppText {
  AppText._();

  static const fontFamily = 'PlusJakartaSans';

  static const display = TextStyle(
    fontSize: 32,
    height: 1.2,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
  );
  static const headline = TextStyle(
    fontSize: 24,
    height: 1.25,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
  );
  static const title = TextStyle(
    fontSize: 18,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );
  static const body = TextStyle(
    fontSize: 15,
    height: 1.5,
    fontWeight: FontWeight.w500,
  );
  static const label = TextStyle(
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w700,
  );

  /// Maps the scale onto Material text roles so every built-in widget follows it.
  static TextTheme textTheme(Color color, Color muted) => TextTheme(
    displayLarge: display.copyWith(color: color),
    displayMedium: display.copyWith(color: color),
    displaySmall: headline.copyWith(color: color),
    headlineLarge: headline.copyWith(color: color),
    headlineMedium: headline.copyWith(color: color),
    headlineSmall: title.copyWith(fontSize: 20, color: color),
    titleLarge: title.copyWith(color: color),
    titleMedium: title.copyWith(fontSize: 16, color: color),
    titleSmall: label.copyWith(fontSize: 14, color: color),
    bodyLarge: body.copyWith(fontSize: 16, color: color),
    bodyMedium: body.copyWith(color: color),
    bodySmall: body.copyWith(fontSize: 13, color: muted),
    labelLarge: label.copyWith(fontSize: 15, color: color),
    labelMedium: label.copyWith(color: color),
    labelSmall: label.copyWith(fontSize: 12, color: muted),
  ).apply(fontFamily: fontFamily);
}
