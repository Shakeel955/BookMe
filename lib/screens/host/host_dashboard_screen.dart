import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/status_chip.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import '../stay_details/stay_detail_screen.dart';
import '../trips/trips_screen.dart';
import 'add_listing_wizard_screen.dart';
import 'host_calendar_screen.dart';

class HostDashboardScreen extends StatefulWidget {
  final VoidCallback onSwitchToGuestMode;
  const HostDashboardScreen({super.key, required this.onSwitchToGuestMode});

  @override
  State<HostDashboardScreen> createState() => _HostDashboardScreenState();
}

class _HostDashboardScreenState extends State<HostDashboardScreen> {
  late final _listings = DatabaseService().watchHostStays();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: widget.onSwitchToGuestMode),
          title: const Text('Host dashboard'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Listings'),
              Tab(text: 'Reservations'),
              Tab(text: 'Calendar'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            DataPanel(
              stream: _listings,
              content: (context, stays) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      StatTile(
                        icon: Icons.apartment_outlined,
                        label: 'Properties',
                        value:
                            '${stays.where((s) => s.approval != 'archived').length}',
                      ),
                      const SizedBox(width: AppSpacing.md),
                      StatTile(
                        icon: Icons.check_circle_outline,
                        label: 'Published',
                        value:
                            '${stays.where((s) => s.approval == 'published').length}',
                      ),
                      const SizedBox(width: AppSpacing.md),
                      StatTile(
                        icon: Icons.hourglass_empty,
                        label: 'In review',
                        value:
                            '${stays.where((s) => s.approval == 'pending').length}',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AddListingWizardScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Submit a property'),
                  ),
                  if (stays.isEmpty)
                    const EmptyState(
                      icon: Icons.apartment_outlined,
                      message: 'Your properties and their approval status will appear here.',
                    ),
                  for (final stay in stays)
                    Card(
                      child: ListTile(
                        title: Text(stay.name),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusChip.listing(stay.approval),
                              Text(
                                'From ${rupees(stay.startingPricePerNight)}',
                              ),
                            ],
                          ),
                        ),
                        trailing: stay.approval == 'archived'
                            ? const Icon(Icons.chevron_right)
                            : IconButton(
                                tooltip: 'Edit property',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AddListingWizardScreen(editing: stay),
                                  ),
                                ),
                              ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => StayDetailScreen(
                              stay: stay,
                              allowReservation: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const TripsScreen(host: true),
            const HostCalendarScreen(),
          ],
        ),
      ),
    );
  }
}
