import 'package:flutter/material.dart';

import '../../models/booking_model.dart';
import '../../services/booking_repository.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../theme/app_theme.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';
import 'trip_detail_screen.dart';

class TripsScreen extends StatefulWidget {
  final bool host;
  final bool admin;
  const TripsScreen({super.key, this.host = false, this.admin = false});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

/// Reservations that are overdue for an action by the host or an admin.
class _NeedsAttention extends StatefulWidget {
  final bool admin;
  const _NeedsAttention({required this.admin});

  @override
  State<_NeedsAttention> createState() => _NeedsAttentionState();
}

class _NeedsAttentionState extends State<_NeedsAttention> {
  late final Stream<List<BookingModel>> _stream = DatabaseService()
      .watchNeedsAttention(admin: widget.admin);
  final _repository = BookingRepository();
  String? _working;

  Future<void> _run(
    BookingModel booking,
    Future<void> Function() action,
  ) async {
    setState(() => _working = booking.bookingCode);
    try {
      await action();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<BookingModel>>(
      stream: _stream,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <BookingModel>[];
        if (items.isEmpty) return const SizedBox.shrink();
        return Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Needs attention (${items.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final booking in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${booking.stay.name} · ${booking.guestName}'),
                    subtitle: Text(
                      booking.status == BookingStatus.confirmed
                          ? 'Guest did not check in on ${displayDate(booking.checkIn)}'
                          : 'Stay ended on ${displayDate(booking.checkOut)}'
                                '${booking.paymentStatus == 'dueAtProperty' ? ' · payment due' : ''}',
                    ),
                    trailing: _working == booking.bookingCode
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _action(booking),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TripDetailScreen(
                          bookingCode: booking.bookingCode,
                          operatorMode: true,
                          admin: widget.admin,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _action(BookingModel booking) {
    if (booking.status == BookingStatus.confirmed) {
      return TextButton(
        onPressed: () =>
            _run(booking, () => _repository.markNoShow(booking.bookingCode)),
        child: const Text('Mark no-show'),
      );
    }
    final due = booking.paymentStatus == 'dueAtProperty';
    return TextButton(
      onPressed: () => _run(
        booking,
        () => due
            ? _repository.recordPayment(booking.bookingCode)
            : _repository.updateTripStatus(
                booking.bookingCode,
                BookingStatus.completed,
              ),
      ),
      child: Text(due ? 'Record payment' : 'Complete stay'),
    );
  }
}

enum _TripFilter {
  upcoming('Upcoming'),
  past('Past'),
  cancelled('Cancelled');

  final String label;
  const _TripFilter(this.label);

  bool matches(BookingStatus status) => switch (this) {
    upcoming =>
      status == BookingStatus.confirmed || status == BookingStatus.checkedIn,
    past => status == BookingStatus.completed || status == BookingStatus.noShow,
    cancelled => status == BookingStatus.cancelled,
  };
}

class _TripsScreenState extends State<TripsScreen> {
  _TripFilter _filter = _TripFilter.upcoming;
  int _limit = DatabaseService.pageSize;
  late Stream<List<BookingModel>> _trips = _watch();

  Stream<List<BookingModel>> _watch() => DatabaseService().watchBookings(
    host: widget.host,
    admin: widget.admin,
    limit: _limit,
  );

  bool get _operator => widget.host || widget.admin;

  @override
  Widget build(BuildContext context) {
    final page = DataPanel(
      stream: _trips,
      content: (context, all) {
        if (all.isEmpty && !_operator) {
          return const EmptyState(
            icon: Icons.confirmation_number_outlined,
            message: 'Your reservations will appear here.',
          );
        }
        final bookings = _operator
            ? all
            : all.where((booking) => _filter.matches(booking.status)).toList();
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.dockClearance,
          ),
          itemCount: bookings.length + 2,
          itemBuilder: (context, position) {
            if (position == 0) {
              return _operator
                  ? _NeedsAttention(admin: widget.admin)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: SegmentedButton<_TripFilter>(
                        showSelectedIcon: false,
                        segments: [
                          for (final filter in _TripFilter.values)
                            ButtonSegment(
                              value: filter,
                              label: Text(filter.label),
                            ),
                        ],
                        selected: {_filter},
                        onSelectionChanged: (selection) =>
                            setState(() => _filter = selection.first),
                      ),
                    );
            }
            final index = position - 1;
            if (index == bookings.length) {
              if (bookings.isEmpty && !_operator) {
                return EmptyState(
                  message: 'No ${_filter.label.toLowerCase()} reservations.',
                );
              }
              if (bookings.isEmpty) {
                return const EmptyState(message: 'No reservations yet.');
              }
              return all.length >= _limit
                  ? Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextButton(
                        onPressed: () {
                          _limit += DatabaseService.pageSize;
                          setState(() => _trips = _watch());
                        },
                        child: const Text('Load more'),
                      ),
                    )
                  : const SizedBox.shrink();
            }
            final booking = bookings[index];
            return Card(
              child: ListTile(
                leading: const Icon(Icons.confirmation_number_outlined),
                title: Text(booking.stay.name),
                subtitle: Text(
                  '${displayDate(booking.checkIn)} – ${displayDate(booking.checkOut)}'
                  '${_operator ? '\n${booking.guestName}' : ''}',
                ),
                isThreeLine: _operator,
                trailing: StatusChip.booking(booking.status),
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
