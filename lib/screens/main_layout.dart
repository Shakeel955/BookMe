import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/email_verification_banner.dart';
import 'discover/home_screen.dart';
import 'profile/saved_stays_screen.dart';
import 'trips/trips_screen.dart';
import 'profile/profile_screen.dart';
import 'host/host_dashboard_screen.dart';

class MainLayout extends StatefulWidget {
  final int initialTab;
  const MainLayout({super.key, this.initialTab = 0});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  late int _currentIndex;
  bool _isHostMode = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
  }

  void _toggleHostMode(bool isHost) {
    setState(() {
      _isHostMode = isHost;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isHostMode) {
      return HostDashboardScreen(
        onSwitchToGuestMode: () => _toggleHostMode(false),
      );
    }

    final List<Widget> screens = [
      const HomeScreen(),
      const SavedStaysScreen(),
      const TripsScreen(),
      ProfileScreen(onToggleHostMode: _toggleHostMode),
    ];
    final wide = MediaQuery.sizeOf(context).width >= AppSpacing.wideBreakpoint;
    final content = Column(
      children: [
        const EmailVerificationBanner(),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: IndexedStack(index: _currentIndex, children: screens),
            ),
          ),
        ),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (index) =>
                  setState(() => _currentIndex = index),
              destinations: [
                for (final item in _destinations)
                  NavigationRailDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: Text(item.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        ),
      );
    }

    final brightness = Theme.of(context).brightness;
    return Scaffold(
      extendBody: true,
      body: content,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            0,
            AppSpacing.xl,
            AppSpacing.lg,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: brightness == Brightness.dark
                  ? AppColors.darkSurfaceHigh
                  : AppColors.navy,
              borderRadius: AppRadius.large,
              boxShadow: AppShadows.floating(brightness),
            ),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                backgroundColor: Colors.transparent,
                height: 68,
                indicatorColor: AppColors.lime,
                indicatorShape: const StadiumBorder(),
                iconTheme: WidgetStateProperty.resolveWith(
                  (states) => IconThemeData(
                    color: states.contains(WidgetState.selected)
                        ? AppColors.navy
                        : Colors.white70,
                  ),
                ),
                labelTextStyle: WidgetStateProperty.resolveWith(
                  (states) => TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: 12,
                    fontWeight: states.contains(WidgetState.selected)
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: _currentIndex,
                onDestinationSelected: (index) =>
                    setState(() => _currentIndex = index),
                destinations: [
                  for (final item in _destinations)
                    NavigationDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: item.label,
                      tooltip: item.label,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _destinations = [
    (icon: Icons.home_outlined, selectedIcon: Icons.home_filled, label: 'Home'),
    (
      icon: Icons.favorite_outline_rounded,
      selectedIcon: Icons.favorite_rounded,
      label: 'Saved',
    ),
    (
      icon: Icons.confirmation_number_outlined,
      selectedIcon: Icons.confirmation_number_rounded,
      label: 'Trips',
    ),
    (
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];
}
