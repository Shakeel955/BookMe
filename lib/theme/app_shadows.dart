import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppShadows {
  AppShadows._();

  static List<BoxShadow> card(Brightness brightness) =>
      brightness == Brightness.dark
      ? const []
      : [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ];

  static List<BoxShadow> floating(Brightness brightness) => [
    BoxShadow(
      color: Colors.black.withValues(
        alpha: brightness == Brightness.dark ? 0.5 : 0.14,
      ),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];
}
