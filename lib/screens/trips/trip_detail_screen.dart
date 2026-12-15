import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/booking_model.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import 'write_review_screen.dart';

class TripDetailScreen extends StatefulWidget {
  final String bookingCode;
  final bool operatorMode;
  final bool admin;
  const TripDetailScreen({
    super.key,
    required this.bookingCode,
    this.operatorMode = false,
    this.admin = false,
  });

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  final _db = DatabaseService();
  late final _booking = _db.watchBooking(widget.bookingCode);
  bool _busy = false;

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _cancel() async {
    if (await _confirm(
          'Cancel reservation?',
          'This will release the room for other guests.',
        ) &&
        mounted) {
      await _perform(() => _db.cancel(widget.bookingCode));
    }
  }

  Future<void> _reschedule(BookingModel booking) async {
    final dates = await selectStayDates(
      context,
      initial: DateTimeRangeInput(booking.checkIn, booking.checkOut),
    );
    if (dates == null || !mounted) return;
    if (await _confirm(
          'Change your dates?',
          'Availability and the total will be recalculated for the new dates.',
        ) &&
        mounted) {
      await _perform(() => _db.reschedule(widget.bookingCode, dates));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reservation')),
      body: DataPanel(
        stream: _booking,
        content: (context, booking) {
          final today = pakistanToday();
          final checkIn = calendarDate(booking.checkIn);
          final checkOut = calendarDate(booking.checkOut);
          final hasActiveReservation =
              booking.status == BookingStatus.confirmed ||
              booking.status == BookingStatus.pending;
          final canChange =
              hasActiveReservation &&
              booking.paymentMethod == 'Pay at property' &&
              (checkIn.isAfter(today) || widget.admin);
          final canCheckIn =
              widget.operatorMode &&
              booking.status == BookingStatus.confirmed &&
              !today.isBefore(checkIn) &&
              today.isBefore(checkOut);
          final canComplete =
              widget.operatorMode &&
              booking.status == BookingStatus.checkedIn &&
              !today.isBefore(checkOut) &&
              (booking.paymentStatus == 'paidAtProperty' ||
                  booking.paymentStatus.isEmpty);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                booking.stay.name,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(bookingStatusLabel(booking.status)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Booking reference'),
                subtitle: Text(booking.bookingCode),
                trailing: IconButton(
                  tooltip: 'Copy booking reference',
                  icon: const Icon(Icons.copy),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: booking.bookingCode),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Booking reference copied.'),
                        ),
                      );
                    }
                  },
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(booking.room.name),
                subtitle: Text(
                  '${booking.guestCount} guest(s) · ${booking.nights} night(s)',
                ),
              ),
              Text(
                '${displayDate(booking.checkIn)} – ${displayDate(booking.checkOut)}',
              ),
              Text(booking.stay.address),
              const Divider(height: 28),
              Text('Guest · ${booking.guestName}'),
              Text(booking.guestPhone),
              const Divider(height: 28),
              Text('Room subtotal · ${rupees(booking.roomSubtotal)}'),
              Text('Service fee · ${rupees(booking.serviceFee)}'),
              if (booking.studentDiscount > 0)
                Text('Student discount · −${rupees(booking.studentDiscount)}'),
              Text(
                'Total · ${rupees(booking.totalAmount)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(switch (booking.paymentStatus) {
                'dueAtProperty' => 'Payment due at the property',
                'paidAtProperty' => 'Payment recorded by the property',
                'cancelled' => 'Payment cancelled',
                _ => booking.paymentMethod,
              }),
              const SizedBox(height: 20),
              if (canChange && !widget.operatorMode)
                OutlinedButton(
                  onPressed: _busy ? null : () => _reschedule(booking),
                  child: const Text('Change dates'),
                ),
              if (canChange && (!widget.operatorMode || widget.admin))
                OutlinedButton(
                  onPressed: _busy ? null : _cancel,
                  child: const Text('Cancel reservation'),
                ),
              if (canCheckIn)
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(
                          () => _db.updateTripStatus(
                            booking.bookingCode,
                            BookingStatus.checkedIn,
                          ),
                        ),
                  child: const Text('Check guest in'),
                ),
              if (widget.operatorMode &&
                  booking.status == BookingStatus.checkedIn &&
                  booking.paymentStatus == 'dueAtProperty')
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _confirm(
                                'Record payment?',
                                'Confirm the property received ${rupees(booking.totalAmount)}.',
                              ) &&
                              mounted) {
                            await _perform(
                              () => _db.perform('recordPayment', {
                                'bookingCode': booking.bookingCode,
                              }),
                            );
                          }
                        },
                  child: const Text('Record payment received'),
                ),
              if (canComplete)
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(
                          () => _db.updateTripStatus(
                            booking.bookingCode,
                            BookingStatus.completed,
                          ),
                        ),
                  child: const Text('Complete stay'),
                ),
              if (!widget.operatorMode &&
                  booking.status == BookingStatus.completed)
                if (booking.reviewSubmitted)
                  const Text('Review submitted')
                else
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            WriteReviewScreen(bookingCode: booking.bookingCode),
                      ),
                    ),
                    child: const Text('Write a review'),
                  ),
              if (_busy) const LinearProgressIndicator(),
            ],
          );
        },
      ),
    );
  }
}
