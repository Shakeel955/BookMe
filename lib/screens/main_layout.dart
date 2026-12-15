import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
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
      HomeScreen(onSwitchToHostMode: () => _toggleHostMode(true)),
      const SavedStaysScreen(),
      const TripsScreen(),
      ProfileScreen(onToggleHostMode: _toggleHostMode),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              color: AppTheme.secondary,
              borderRadius: BorderRadius.circular(36),
              boxShadow: AppTheme.floatingShadow,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildNavItem(0, Icons.home_filled, Icons.home_outlined),
                _buildNavItem(
                  1,
                  Icons.favorite_rounded,
                  Icons.favorite_outline_rounded,
                ),
                _buildNavItem(
                  2,
                  Icons.confirmation_number_rounded,
                  Icons.confirmation_number_outlined,
                ),
                _buildNavItem(
                  3,
                  Icons.person_rounded,
                  Icons.person_outline_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData activeIcon, IconData inactiveIcon) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.lime : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          isSelected ? activeIcon : inactiveIcon,
          color: isSelected ? AppTheme.secondary : Colors.white60,
          size: 24,
        ),
      ),
    );
  }
}
