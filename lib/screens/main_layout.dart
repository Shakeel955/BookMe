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
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        backgroundColor: Colors.white,
        elevation: 8,
        indicatorColor: AppTheme.primaryLight,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded, color: AppTheme.primary),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline_rounded),
            selectedIcon: Icon(Icons.favorite_rounded, color: AppTheme.primary),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.confirmation_number_outlined),
            selectedIcon: Icon(Icons.confirmation_number_rounded, color: AppTheme.primary),
            label: 'My Trips',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
