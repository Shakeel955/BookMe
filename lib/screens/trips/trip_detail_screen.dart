import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/booking_model.dart';
import '../../services/booking_repository.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/status_chip.dart';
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
  final _bookings = BookingRepository();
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
      await _perform(() => _bookings.cancel(widget.bookingCode));
    }
  }

  Future<void> _hostCancel() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this reservation?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'The room is released and the guest is notified with your reason.',
            ),
            TextField(
              controller: controller,
              maxLength: 300,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason for the guest',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Cancel reservation'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    if (reason.isEmpty) {
      showOperationError(
        context,
        const BookingServiceException('Give the guest a reason.'),
      );
      return;
    }
    await _perform(() => _bookings.cancel(widget.bookingCode, reason: reason));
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
      await _perform(() => _bookings.reschedule(widget.bookingCode, dates));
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
              booking.status == BookingStatus.confirmed;
          final canMarkNoShow =
              widget.operatorMode &&
              booking.status == BookingStatus.confirmed &&
              today.isAfter(checkIn);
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
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip.booking(booking.status),
              ),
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
              if (widget.operatorMode &&
                  !widget.admin &&
                  booking.status == BookingStatus.confirmed)
                OutlinedButton(
                  onPressed: _busy ? null : _hostCancel,
                  child: const Text('Cancel reservation'),
                ),
              if (canMarkNoShow)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _confirm(
                                'Mark as no-show?',
                                'The guest did not arrive. The remaining nights are released.',
                              ) &&
                              mounted) {
                            await _perform(
                              () => _bookings.markNoShow(booking.bookingCode),
                            );
                          }
                        },
                  child: const Text('Mark as no-show'),
                ),
              if (canCheckIn)
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(
                          () => _bookings.updateTripStatus(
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
                              () =>
                                  _bookings.recordPayment(booking.bookingCode),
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
                          () => _bookings.updateTripStatus(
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
