import 'package:flutter/material.dart';

/// Brand colours and the extra semantic colours Material does not provide.
/// Everything else comes from the ColorScheme (see app_theme.dart).
class AppColors {
  AppColors._();

  static const primary = Color(0xFF4338FF);
  static const primaryDark = Color(0xFF312E81);
  static const primaryLight = Color(0xFFEEF2FF);
  static const lime = Color(0xFFC8F32B);
  static const limeDark = Color(0xFF8BAB12);
  static const navy = Color(0xFF0F172A);
  static const navyCard = Color(0xFF1E293B);
  static const amber = Color(0xFFF59E0B);

  // Light theme
  static const lightBackground = Color(0xFFF5F7FB);
  static const lightSurface = Colors.white;
  static const lightText = Color(0xFF0F172A);
  static const lightMuted = Color(0xFF475569); // 7.6:1 on white
  static const lightBorder = Color(0xFFE2E8F0);
  static const lightError = Color(0xFFDC2626);

  // Dark theme
  static const darkBackground = Color(0xFF0B1020);
  static const darkSurface = Color(0xFF151B2E);
  static const darkSurfaceHigh = Color(0xFF1E263D);
  static const darkText = Color(0xFFF1F5F9);
  static const darkMuted = Color(0xFF9CA8BC); // 7:1 on darkSurface
  static const darkBorder = Color(0xFF2A3350);
  static const darkPrimary = Color(0xFF9A94FF);
  static const darkError = Color(0xFFF87171);
}

/// Colours that differ between light and dark but are not in ColorScheme.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color muted;
  final Color border;
  final Color surfaceAlt;
  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color info;
  final Color infoContainer;
  final Color skeleton;
  final Color skeletonHighlight;

  const AppPalette({
    required this.muted,
    required this.border,
    required this.surfaceAlt,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.info,
    required this.infoContainer,
    required this.skeleton,
    required this.skeletonHighlight,
  });

  static const light = AppPalette(
    muted: AppColors.lightMuted,
    border: AppColors.lightBorder,
    surfaceAlt: Color(0xFFF1F5F9),
    success: Color(0xFF047857),
    successContainer: Color(0xFFD1FAE5),
    warning: Color(0xFF92400E),
    warningContainer: Color(0xFFFEF3C7),
    info: AppColors.primaryDark,
    infoContainer: AppColors.primaryLight,
    skeleton: Color(0xFFE2E8F0),
    skeletonHighlight: Color(0xFFF1F5F9),
  );

  static const dark = AppPalette(
    muted: AppColors.darkMuted,
    border: AppColors.darkBorder,
    surfaceAlt: AppColors.darkSurfaceHigh,
    success: Color(0xFF6EE7B7),
    successContainer: Color(0xFF064E3B),
    warning: Color(0xFFFCD34D),
    warningContainer: Color(0xFF451A03),
    info: Color(0xFFC7D2FE),
    infoContainer: Color(0xFF26226B),
    skeleton: Color(0xFF232C47),
    skeletonHighlight: Color(0xFF2E3858),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) =>
      t < 0.5 ? this : (other as AppPalette? ?? this);
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
