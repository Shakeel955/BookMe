import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/booking_dates.dart';
import 'database_service.dart' show BookingServiceException;
import 'repository_support.dart';

/// Lets a host take dates out of sale. availability/{stayId}_{roomIndex}
/// keeps blocked[day] = units blocked; firestore.rules lets only the host of
/// the stay change it, for future days, and never above the free units.
class AvailabilityRepository {
  AvailabilityRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const maxNightsPerWrite = 14;

  DocumentReference<Map<String, dynamic>> _ref(String stayId, int roomIndex) =>
      _db.collection('availability').doc('${stayId}_$roomIndex');

  Stream<Map<String, dynamic>?> watch(String stayId, int roomIndex) =>
      _ref(stayId, roomIndex).snapshots().map((doc) => doc.data());

  /// Blocks [units] units of the room on each night in [nights] starting at
  /// [startDay] (day number); 0 units unblocks. Longer ranges are saved in
  /// steps of 14 nights.
  Future<void> setBlocked({
    required String stayId,
    required int roomIndex,
    required int startDay,
    required int nights,
    required int units,
  }) async {
    requireUid();
    if (startDay < pakistanTodayNumber()) {
      throw const BookingServiceException('Choose dates from today onwards.');
    }
    if (nights < 1 || startDay + nights > pakistanTodayNumber() + 366) {
      throw const BookingServiceException('Choose dates within the next year.');
    }
    for (var offset = 0; offset < nights; offset += maxNightsPerWrite) {
      final chunk = nights - offset < maxNightsPerWrite
          ? nights - offset
          : maxNightsPerWrite;
      await _setChunk(stayId, roomIndex, startDay + offset, chunk, units);
    }
  }

  /// Housekeeping: deletes day keys that are already in the past from the
  /// stay's availability documents (the rules allow anyone signed in to do
  /// this, 14 days per write) so they do not grow for ever. Best effort.
  Future<void> pruneStay(String stayId) async {
    try {
      final today = pakistanTodayNumber();
      final docs = await _db
          .collection('availability')
          .where('stayId', isEqualTo: stayId)
          .get();
      for (final doc in docs.docs) {
        final data = doc.data();
        final booked = readDayCounts(data['booked']);
        final blocked = readDayCounts(data['blocked']);
        while (true) {
          final past = [
            for (final key in [...booked.keys, ...blocked.keys])
              if (int.tryParse(key) case final day? when day < today) day,
          ];
          if (past.isEmpty) break;
          final from = past.reduce((a, b) => a < b ? a : b);
          final count = [
            maxNightsPerWrite,
            today - from,
          ].reduce((a, b) => a < b ? a : b);
          for (var offset = 0; offset < count; offset++) {
            booked.remove('${from + offset}');
            blocked.remove('${from + offset}');
          }
          await doc.reference.set({
            'stayId': stayId,
            'roomIndex': data['roomIndex'],
            'booked': booked,
            'blocked': blocked,
            if (data['lastBooking'] != null) 'lastBooking': data['lastBooking'],
            'updatedAt': FieldValue.serverTimestamp(),
            'pruneFrom': from,
            'pruneNights': count,
          });
        }
      }
    } on Object {
      // Housekeeping only; the next visit tries again.
    }
  }

  Future<void> _setChunk(
    String stayId,
    int roomIndex,
    int start,
    int nights,
    int units,
  ) {
    final ref = _ref(stayId, roomIndex);
    final stayRef = _db.collection('stays').doc(stayId);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final stay = (await transaction.get(stayRef)).data();
        if (stay == null) {
          throw const BookingServiceException('Listing not found.');
        }
        final rooms = stay['rooms'] as List;
        if (roomIndex >= rooms.length) {
          throw const BookingServiceException('Room not found.');
        }
        final beds = ((rooms[roomIndex] as Map)['bedsAvailable'] as num)
            .toInt();
        if (units < 0 || units > beds) {
          throw BookingServiceException(
            'Choose between 0 and $beds units for this room.',
          );
        }
        final current = (await transaction.get(ref)).data();
        final booked = Map<String, dynamic>.from(
          (current?['booked'] as Map?) ?? const {},
        );
        final blocked = Map<String, dynamic>.from(
          (current?['blocked'] as Map?) ?? const {},
        );
        for (var day = start; day < start + nights; day++) {
          final taken = (booked['$day'] as num?)?.toInt() ?? 0;
          if (units + taken > beds) {
            throw BookingServiceException(
              '${displayDate(dateFromDayNumber(day))} already has $taken '
              'booked unit(s). Cancel those reservations or block fewer units.',
            );
          }
          if (units == 0) {
            blocked.remove('$day');
          } else {
            blocked['$day'] = units;
          }
        }
        transaction.set(ref, {
          'stayId': stayId,
          'roomIndex': roomIndex,
          'booked': booked,
          'blocked': blocked,
          if (current?['lastBooking'] != null)
            'lastBooking': current!['lastBooking'],
          'updatedAt': FieldValue.serverTimestamp(),
          'blockFrom': start,
          'blockNights': nights,
        });
      }),
    );
  }
}
