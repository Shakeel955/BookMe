import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';
import '../../models/stay_model.dart';
import '../../services/availability_repository.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';

/// Host calendar: take dates out of sale for a room, or put them back.
class HostCalendarScreen extends StatefulWidget {
  const HostCalendarScreen({super.key});

  @override
  State<HostCalendarScreen> createState() => _HostCalendarScreenState();
}

class _HostCalendarScreenState extends State<HostCalendarScreen> {
  final _repository = AvailabilityRepository();
  late final _stays = DatabaseService().watchHostStays();
  String? _stayId;
  int _roomIndex = 0;
  bool _busy = false;
  final _pruned = <String>{};

  Future<void> _run(Future<void> Function() action) async {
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

  Future<void> _block(StayModel stay) async {
    final today = pakistanToday();
    final range = await showDateRangePicker(
      context: context,
      helpText: 'Dates to block',
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (range == null || !mounted) return;
    final beds = stay.rooms[_roomIndex].bedsAvailable;
    final units = beds == 1 ? 1 : await _askUnits(beds);
    if (units == null || !mounted) return;
    final nights =
        DateTimeRangeInput(range.start, range.end).nights + 1; // inclusive
    await _run(
      () => _repository.setBlocked(
        stayId: stay.id,
        roomIndex: _roomIndex,
        startDay: dayNumber(range.start),
        nights: nights,
        units: units,
      ),
    );
  }

  Future<int?> _askUnits(int beds) {
    var units = beds;
    return showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Units to block'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Block fewer units',
                onPressed: units > 1 ? () => setLocal(() => units--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$units of $beds'),
              IconButton(
                tooltip: 'Block more units',
                onPressed: units < beds ? () => setLocal(() => units++) : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(units),
              child: const Text('Block'),
            ),
          ],
        ),
      ),
    );
  }

  /// Groups consecutive blocked days with the same unit count.
  List<({int start, int nights, int units})> _ranges(
    Map<String, dynamic>? availability,
  ) {
    final blocked = <int, int>{};
    ((availability?['blocked'] as Map?) ?? const {}).forEach((key, value) {
      final day = int.tryParse('$key');
      if (day != null && value is num && value > 0) {
        blocked[day] = value.toInt();
      }
    });
    final days =
        blocked.keys.where((day) => day >= pakistanTodayNumber()).toList()
          ..sort();
    final ranges = <({int start, int nights, int units})>[];
    for (final day in days) {
      final last = ranges.isEmpty ? null : ranges.last;
      if (last != null &&
          last.start + last.nights == day &&
          last.units == blocked[day]) {
        ranges[ranges.length - 1] = (
          start: last.start,
          nights: last.nights + 1,
          units: last.units,
        );
      } else {
        ranges.add((start: day, nights: 1, units: blocked[day]!));
      }
    }
    return ranges;
  }

  @override
  Widget build(BuildContext context) {
    return DataPanel(
      stream: _stays,
      content: (context, allStays) {
        final stays = allStays
            .where(
              (stay) => stay.approval != 'archived' && stay.rooms.isNotEmpty,
            )
            .toList();
        if (stays.isEmpty) {
          return const EmptyState(
            message: 'Submit a property to manage its calendar.',
          );
        }
        final stay = stays.firstWhere(
          (item) => item.id == _stayId,
          orElse: () => stays.first,
        );
        final roomIndex = _roomIndex < stay.rooms.length ? _roomIndex : 0;
        if (_pruned.add(stay.id)) unawaited(_repository.pruneStay(stay.id));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              initialValue: stay.id,
              decoration: const InputDecoration(labelText: 'Property'),
              items: [
                for (final item in stays)
                  DropdownMenuItem(value: item.id, child: Text(item.name)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                      _stayId = value;
                      _roomIndex = 0;
                    }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey('${stay.id}-$roomIndex'),
              initialValue: roomIndex,
              decoration: const InputDecoration(labelText: 'Room type'),
              items: [
                for (final (index, room) in stay.rooms.indexed)
                  DropdownMenuItem(
                    value: index,
                    child: Text('${room.name} · ${room.bedsAvailable} unit(s)'),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _roomIndex = value!),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : () => _block(stay),
              icon: const Icon(Icons.event_busy),
              label: const Text('Block dates'),
            ),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Blocked dates',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            StreamBuilder<Map<String, dynamic>?>(
              stream: _repository.watch(stay.id, roomIndex),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(describeError(snapshot.error!));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final ranges = _ranges(snapshot.data);
                if (ranges.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No dates are blocked for this room.'),
                  );
                }
                return Column(
                  children: [
                    for (final range in ranges)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.event_busy_outlined),
                          title: Text(
                            range.nights == 1
                                ? displayDate(dateFromDayNumber(range.start))
                                : '${displayDate(dateFromDayNumber(range.start))} – '
                                      '${displayDate(dateFromDayNumber(range.start + range.nights - 1))}',
                          ),
                          subtitle: Text(
                            '${range.units} unit(s) blocked · '
                            '${range.nights} night(s)',
                          ),
                          trailing: TextButton(
                            onPressed: _busy
                                ? null
                                : () => _run(
                                    () => _repository.setBlocked(
                                      stayId: stay.id,
                                      roomIndex: roomIndex,
                                      startDay: range.start,
                                      nights: range.nights,
                                      units: 0,
                                    ),
                                  ),
                            child: const Text('Unblock'),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Blocked units cannot be booked. Dates that already have '
              'reservations can only be blocked for the units still free.',
            ),
          ],
        );
      },
    );
  }
}
