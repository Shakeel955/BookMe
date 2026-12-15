import 'package:flutter/material.dart';

import '../../models/stay_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../utils/booking_pricing.dart';
import '../../widgets/data_panel.dart';
import '../trips/trip_detail_screen.dart';

class BookingConfirmScreen extends StatefulWidget {
  final StayModel stay;
  final RoomOption room;
  const BookingConfirmScreen({
    super.key,
    required this.stay,
    required this.room,
  });

  @override
  State<BookingConfirmScreen> createState() => _BookingConfirmScreenState();
}

class _BookingConfirmScreenState extends State<BookingConfirmScreen> {
  final _db = DatabaseService();
  final _form = GlobalKey<FormState>();
  late final _reference = _db.newBookingCode();
  late final _name = TextEditingController(
    text: AuthService().currentUser?.name,
  );
  late final _phone = TextEditingController(
    text: AuthService().currentUser?.phone,
  );
  DateTimeRangeInput? _dates;
  int _guests = 1;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _reserve() async {
    final dates = _dates;
    if (_busy || dates == null || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final booking = await _db.reserve(
        bookingCode: _reference,
        stayId: widget.stay.id,
        roomId: widget.room.id,
        dates: dates,
        guests: _guests,
        guestName: _name.text.trim(),
        guestPhone: _phone.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TripDetailScreen(bookingCode: booking.bookingCode),
        ),
      );
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = _dates;
    final theme = Theme.of(context);
    final price = dates == null
        ? null
        : calculateBookingPrice(
            roomPrice: widget.room.pricePerNight,
            nights: dates.nights,
            isStudentVerified:
                AuthService().currentUser?.studentStatus ==
                StudentVerificationStatus.verified,
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Reserve a stay')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(widget.stay.name, style: theme.textTheme.headlineSmall),
              Text(
                '${widget.room.name} · ${rupees(widget.room.pricePerNight)} per night',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  dates == null
                      ? 'Choose check-in and check-out'
                      : '${displayDate(dates.start)} – ${displayDate(dates.end)}',
                ),
                onPressed: _busy
                    ? null
                    : () async {
                        final selected = await selectStayDates(
                          context,
                          initial: dates,
                        );
                        if (mounted && selected != null) {
                          setState(() => _dates = selected);
                        }
                      },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _guests,
                decoration: const InputDecoration(labelText: 'Guests'),
                items: [
                  for (var i = 1; i <= widget.room.guestCapacity; i++)
                    DropdownMenuItem(value: i, child: Text('$i')),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _guests = value!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                enabled: !_busy,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Guest name'),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Enter a guest name.' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phone,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Guest phone'),
                validator: (value) {
                  final digits = value!.replaceAll(RegExp(r'\D'), '');
                  return digits.length >= 7 && digits.length <= 15
                      ? null
                      : 'Enter a valid phone number.';
                },
              ),
              const SizedBox(height: 20),
              if (price != null) ...[
                Text('${dates!.nights} nights · ${rupees(price.roomSubtotal)}'),
                Text('Service fee · ${rupees(price.serviceFee)}'),
                if (price.studentDiscount > 0)
                  Text('Student discount · −${rupees(price.studentDiscount)}'),
                Text(
                  'Estimated total · ${rupees(price.total)}',
                  style: theme.textTheme.titleLarge,
                ),
              ],
              const SizedBox(height: 12),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.payments_outlined),
                title: Text('Pay at the property'),
                subtitle: Text(
                  'Payment is due at the property when you arrive.',
                ),
              ),
              const SizedBox(height: 12),
              Text(widget.stay.cancellationPolicy),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy || dates == null ? null : _reserve,
                child: Text(_busy ? 'Reserving…' : 'Confirm reservation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
