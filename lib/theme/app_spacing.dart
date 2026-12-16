/// Spacing scale (logical pixels).
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Space reserved under scrolling lists for the floating navigation dock.
  static const double dockClearance = 110;

  /// Content never grows wider than this on large screens.
  static const double maxContentWidth = 1200;

  /// From this width the bottom dock becomes a navigation rail.
  static const double wideBreakpoint = 840;
}
