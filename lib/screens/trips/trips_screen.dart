import 'package:flutter/material.dart';

import '../../models/booking_model.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import 'trip_detail_screen.dart';

class TripsScreen extends StatefulWidget {
  final bool host;
  final bool admin;
  const TripsScreen({super.key, this.host = false, this.admin = false});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late final _trips = DatabaseService().watchBookings(
    host: widget.host,
    admin: widget.admin,
  );
  bool get _operator => widget.host || widget.admin;

  @override
  Widget build(BuildContext context) {
    final page = DataPanel(
      stream: _trips,
      content: (context, bookings) {
        if (bookings.isEmpty) {
          return Center(
            child: Text(
              _operator
                  ? 'No reservations yet.'
                  : 'Your reservations will appear here.',
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 110),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            final booking = bookings[index];
            return Card(
              child: ListTile(
                leading: const Icon(Icons.confirmation_number_outlined),
                title: Text(booking.stay.name),
                subtitle: Text(
                  '${displayDate(booking.checkIn)} – ${displayDate(booking.checkOut)}\n'
                  '${bookingStatusLabel(booking.status)}'
                  '${_operator ? ' · ${booking.guestName}' : ''}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TripDetailScreen(
                      bookingCode: booking.bookingCode,
                      operatorMode: _operator,
                      admin: widget.admin,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (_operator) return page;
    return Scaffold(
      appBar: AppBar(title: const Text('My trips')),
      body: page,
    );
  }
}
