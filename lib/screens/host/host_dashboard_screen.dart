import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import '../stay_details/stay_detail_screen.dart';
import '../trips/trips_screen.dart';
import 'add_listing_wizard_screen.dart';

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
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: widget.onSwitchToGuestMode),
          title: const Text('Host dashboard'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Listings'),
              Tab(text: 'Reservations'),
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
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Your properties and their approval status will appear here.',
                      ),
                    ),
                  for (final stay in stays)
                    Card(
                      child: ListTile(
                        title: Text(stay.name),
                        subtitle: Text(
                          '${stay.approval} · From ${rupees(stay.startingPricePerNight)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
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
          ],
        ),
      ),
    );
  }
}
