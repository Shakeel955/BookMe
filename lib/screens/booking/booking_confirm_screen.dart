import 'package:flutter/material.dart';

import '../../models/stay_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/booking_repository.dart';
import '../../utils/booking_dates.dart';
import '../../utils/booking_pricing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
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
  final _bookings = BookingRepository();
  final _form = GlobalKey<FormState>();
  late final _reference = _bookings.newBookingCode();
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
      await _bookings.reserve(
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
          builder: (_) => TripDetailScreen(bookingCode: _reference),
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
            roomPrice: widget.room.pricePerNight.round(),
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
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(widget.stay.name, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${widget.room.name} · ${rupees(widget.room.pricePerNight)} per night',
              ),
              const SizedBox(height: AppSpacing.lg),
              _Step(
                number: 1,
                title: 'Dates',
                done: dates != null,
                child: OutlinedButton.icon(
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
              ),
              _Step(
                number: 2,
                title: 'Guests',
                done: true,
                child: DropdownButtonFormField<int>(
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
              ),
              _Step(
                number: 3,
                title: 'Contact',
                done:
                    _name.text.trim().isNotEmpty &&
                    _phone.text.trim().isNotEmpty,
                child: Column(
                  children: [
                    AppTextField(
                      controller: _name,
                      enabled: !_busy,
                      maxLength: 100,
                      label: 'Guest name',
                      prefixIcon: Icons.person_outline,
                      onChanged: (_) => setState(() {}),
                      validator: (value) =>
                          value!.trim().isEmpty ? 'Enter a guest name.' : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: _phone,
                      enabled: !_busy,
                      keyboardType: TextInputType.phone,
                      label: 'Guest phone',
                      prefixIcon: Icons.phone_outlined,
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        final digits = value!.replaceAll(RegExp(r'\D'), '');
                        return digits.length >= 7 && digits.length <= 15
                            ? null
                            : 'Enter a valid phone number.';
                      },
                    ),
                  ],
                ),
              ),
              _Step(
                number: 4,
                title: 'Summary',
                done: price != null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (price == null)
                      const Text('Choose your dates to see the price.')
                    else ...[
                      _PriceRow(
                        '${dates!.nights} ${dates.nights == 1 ? 'night' : 'nights'}',
                        rupees(price.roomSubtotal),
                      ),
                      _PriceRow('Service fee', rupees(price.serviceFee)),
                      if (price.studentDiscount > 0)
                        _PriceRow(
                          'Student discount',
                          '−${rupees(price.studentDiscount)}',
                        ),
                      const Divider(height: AppSpacing.xl),
                      _PriceRow(
                        'Estimated total',
                        rupees(price.total),
                        bold: true,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.payments_outlined),
                      title: Text('Pay at the property'),
                      subtitle: Text(
                        'Payment is due at the property when you arrive.',
                      ),
                    ),
                    Text(widget.stay.cancellationPolicy),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                expand: true,
                loading: _busy,
                onPressed: dates == null ? null : _reserve,
                label: 'Confirm reservation',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One numbered step of the reservation form.
class _Step extends StatelessWidget {
  final int number;
  final String title;
  final bool done;
  final Widget child;
  const _Step({
    required this.number,
    required this.title,
    required this.done,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: done
                        ? theme.colorScheme.primary
                        : context.palette.surfaceAlt,
                    foregroundColor: done
                        ? theme.colorScheme.onPrimary
                        : context.palette.muted,
                    child: done && number != 4
                        ? const Icon(Icons.check, size: 16)
                        : Text(
                            '$number',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: done
                                  ? theme.colorScheme.onPrimary
                                  : context.palette.muted,
                            ),
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Semantics(
                    header: true,
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _PriceRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context).textTheme.titleMedium
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(label, style: style)),
          const SizedBox(width: AppSpacing.md),
          Text(value, style: style),
        ],
      ),
    );
  }
}
