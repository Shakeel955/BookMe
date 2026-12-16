import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/booking_model.dart';
import '../models/user_model.dart';
import '../utils/booking_dates.dart';
import '../utils/booking_pricing.dart';
import 'auth_service.dart';
import 'availability_repository.dart';
import 'database_service.dart' show BookingServiceException;
import 'repository_support.dart';

/// Booking actions. Each one is a Firestore transaction; firestore.rules
/// re-checks every price, date and availability change, so these checks only
/// exist to give the user a clear message before the write is attempted.
class BookingRepository {
  BookingRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Longest stay that can be rescheduled; longer stays are cancelled and
  /// booked again (the security rules have a fixed evaluation budget).
  static const maxRescheduleNights = 7;

  /// Open (confirmed or checked-in) reservations one guest may hold.
  static const maxActiveBookings = 5;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _availability(
    String stayId,
    int roomIndex,
  ) => _db.collection('availability').doc('${stayId}_$roomIndex');

  String newBookingCode() => 'BM-${_bookings.doc().id}';

  Future<void> reserve({
    required String bookingCode,
    required String stayId,
    required String roomId,
    required DateTimeRangeInput dates,
    required int guests,
    required String guestName,
    required String guestPhone,
  }) {
    final uid = requireUid();
    final name = guestName.trim();
    final phone = guestPhone.trim();
    if (name.isEmpty || name.length > 100) {
      throw const BookingServiceException(
        'Guest name must be between 1 and 100 characters.',
      );
    }
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\+?[\d ()-]+$').hasMatch(phone) ||
        phone.length > 30 ||
        digits.length < 7 ||
        digits.length > 15) {
      throw const BookingServiceException('Enter a valid phone number.');
    }
    final nights = dates.nights;
    final checkInDay = dayNumber(dates.start);
    final today = pakistanTodayNumber();
    if (checkInDay < today || checkInDay > today + 365) {
      throw const BookingServiceException(
        'Choose a check-in within the next year.',
      );
    }
    if (nights < 1 || nights > maxBookingNights) {
      throw const BookingServiceException(
        'A reservation can be 1 to 14 nights.',
      );
    }
    requireVerifiedEmail('reserve a stay');

    final bookingRef = _bookings.doc(bookingCode);
    final stayRef = _db.collection('stays').doc(stayId);
    final userRef = _user(uid);

    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final existing = await transaction.get(bookingRef);
        if (existing.exists) {
          final previous = existing.data()!;
          if (previous['userId'] != uid) {
            throw const BookingServiceException(
              'This booking reference is unavailable.',
            );
          }
          if ((previous['stay'] as Map?)?['id'] == stayId &&
              previous['checkInDay'] == checkInDay &&
              previous['nights'] == nights) {
            return; // The same reservation was already saved.
          }
          throw const BookingServiceException(
            'This reservation was already saved. Open My trips for its details.',
          );
        }

        final stayDoc = await transaction.get(stayRef);
        final profileDoc = await transaction.get(userRef);
        final stay = stayDoc.data();
        final profile = profileDoc.data();
        if (profile == null) {
          throw const BookingServiceException(
            'Complete your account profile first.',
          );
        }
        if (stay == null || stay['approval'] != 'published') {
          throw const BookingServiceException('This stay is unavailable.');
        }
        if (stay['hostId'] == uid) {
          throw const BookingServiceException(
            'You cannot book your own listing.',
          );
        }
        final rooms = stay['rooms'] as List? ?? const [];
        final roomIndex = rooms.indexWhere(
          (room) => room is Map && room['id'] == roomId,
        );
        if (roomIndex < 0) {
          throw const BookingServiceException(
            'Choose a room with space for all guests.',
          );
        }
        final room = Map<String, dynamic>.from(rooms[roomIndex] as Map);
        final capacity = (room['guestCapacity'] as num?)?.toInt() ?? 1;
        final beds = (room['bedsAvailable'] as num?)?.toInt() ?? 0;
        if (guests < 1 || guests > capacity) {
          throw const BookingServiceException(
            'Choose a room with space for all guests.',
          );
        }
        requireNoRecentAction(profile);
        if (((profile['activeBookings'] as num?)?.toInt() ?? 0) >=
            maxActiveBookings) {
          throw const BookingServiceException(
            'You have 5 open reservations. Complete or cancel one before '
            'booking another.',
          );
        }

        final availabilityRef = _availability(stayId, roomIndex);
        final availability = (await transaction.get(availabilityRef)).data();
        final booked = readDayCounts(availability?['booked']);
        final blocked = readDayCounts(availability?['blocked']);
        final days = dayRange(checkInDay, nights);
        for (final day in days) {
          if ((booked['$day'] ?? 0) + (blocked['$day'] ?? 0) >= beds) {
            throw BookingServiceException(
              'This room is unavailable for ${dayLabel(day)}. '
              'Try different dates.',
            );
          }
        }

        final price = calculateBookingPrice(
          roomPrice: (room['pricePerNight'] as num).round(),
          nights: nights,
          isStudentVerified:
              profile['studentStatus'] ==
              StudentVerificationStatus.verified.index,
        );
        final photos = (stay['photos'] as List? ?? const []).take(1).toList();

        transaction.set(availabilityRef, {
          'stayId': stayId,
          'roomIndex': roomIndex,
          'booked': shiftDayCounts(booked, add: days),
          'blocked': blocked,
          'lastBooking': bookingCode,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(bookingRef, {
          'bookingCode': bookingCode,
          'userId': uid,
          'hostId': stay['hostId'],
          'stay': {
            'id': stayId,
            'hostId': stay['hostId'],
            'name': stay['name'],
            'type': stay['type'],
            'area': stay['area'],
            'city': stay['city'],
            'address': stay['address'],
            'photos': photos,
            'cancellationPolicy': stay['cancellationPolicy'],
            'startingPricePerNight': stay['startingPricePerNight'],
          },
          'roomIndex': roomIndex,
          'room': room,
          'checkIn': dateKey(dates.start),
          'checkOut': dateKey(dates.end),
          'checkInDay': checkInDay,
          'nights': nights,
          'guestCount': guests,
          'guestName': name,
          'guestPhone': phone,
          'roomSubtotal': price.roomSubtotal,
          'serviceFee': price.serviceFee,
          'studentDiscount': price.studentDiscount,
          'promoDiscount': price.promoDiscount,
          'totalAmount': price.total,
          'status': 'confirmed',
          'bookingDate': FieldValue.serverTimestamp(),
          'paymentMethod': 'Pay at property',
          'paymentStatus': 'dueAtProperty',
          'updatedAt': FieldValue.serverTimestamp(),
          'reviewSubmitted': false,
        });
        transaction.update(userRef, {
          'lastActionAt': FieldValue.serverTimestamp(),
          'activeBookings': FieldValue.increment(1),
        });
        writeNotification(
          transaction,
          _db,
          uid: uid,
          title: 'Reservation confirmed',
          message: 'Your reservation at ${stay['name']} is confirmed.',
          refType: 'booking',
          refId: bookingCode,
        );
        writeNotification(
          transaction,
          _db,
          uid: stay['hostId'] as String,
          title: 'New reservation',
          message: 'A guest reserved ${room['name']} at ${stay['name']}.',
          refType: 'booking',
          refId: bookingCode,
        );
      }),
    ).then((_) => AvailabilityRepository(firestore: _db).pruneStay(stayId));
  }

  /// Cancels a confirmed booking. The guest may cancel before the check-in
  /// day; the host must give a [reason]; an admin may cancel at any time.
  Future<void> cancel(String bookingCode, {String? reason}) {
    final uid = requireUid();
    final isAdmin = AuthService().isAdmin;
    final ref = _bookings.doc(bookingCode);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final booking = (await transaction.get(ref)).data();
        if (booking == null) {
          throw const BookingServiceException('Reservation not found.');
        }
        if (booking['status'] == 'cancelled') return;
        final isGuest = booking['userId'] == uid;
        final isHost = booking['hostId'] == uid;
        if (!isGuest && !isHost && !isAdmin) {
          throw const BookingServiceException('Reservation not found.');
        }
        if (booking['status'] != 'confirmed' ||
            (isGuest &&
                !isAdmin &&
                pakistanTodayNumber() >= (booking['checkInDay'] as int))) {
          throw const BookingServiceException(
            'This reservation cannot be changed.',
          );
        }
        final cleanReason = reason?.trim() ?? '';
        if (!isGuest &&
            !isAdmin &&
            (cleanReason.isEmpty || cleanReason.length > 300)) {
          throw const BookingServiceException(
            'Give the guest a reason (up to 300 characters).',
          );
        }

        await _releaseNights(transaction, booking, bookingCode);
        transaction.update(ref, {
          'status': 'cancelled',
          'paymentStatus': 'cancelled',
          'updatedAt': FieldValue.serverTimestamp(),
          if (!isGuest && cleanReason.isNotEmpty) 'cancelReason': cleanReason,
        });
        _giveSlotBack(transaction, booking, bookingCode);
        final shortReason = cleanReason.length > 120
            ? cleanReason.substring(0, 120)
            : cleanReason;
        _notifyBoth(
          transaction,
          booking,
          bookingCode,
          'Reservation cancelled',
          detail: !isGuest && shortReason.isNotEmpty
              ? ' · Reason: $shortReason'
              : '',
        );
      }),
    );
  }

  /// Host or admin: the guest did not arrive. Releases the nights.
  Future<void> markNoShow(String bookingCode) {
    final uid = requireUid();
    final isAdmin = AuthService().isAdmin;
    final ref = _bookings.doc(bookingCode);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final booking = (await transaction.get(ref)).data();
        if (booking == null || (booking['hostId'] != uid && !isAdmin)) {
          throw const BookingServiceException('Reservation not found.');
        }
        if (booking['status'] == 'noShow') return;
        if (booking['status'] != 'confirmed' ||
            pakistanTodayNumber() <= (booking['checkInDay'] as int)) {
          throw const BookingServiceException(
            'This action is unavailable for the current reservation dates or status.',
          );
        }
        await _releaseNights(transaction, booking, bookingCode);
        transaction.update(ref, {
          'status': 'noShow',
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _giveSlotBack(transaction, booking, bookingCode);
        writeNotification(
          transaction,
          _db,
          uid: booking['userId'] as String,
          title: 'Marked as no-show',
          message: '${(booking['stay'] as Map)['name']} · $bookingCode',
          refType: 'booking',
          refId: bookingCode,
        );
      }),
    );
  }

  /// The guest's open-booking counter drops when a booking stops being open.
  /// firestore.rules checks the counter against the booking change.
  void _giveSlotBack(
    Transaction transaction,
    Map<String, dynamic> booking,
    String bookingCode,
  ) {
    transaction.update(_user(booking['userId'] as String), {
      'activeBookings': FieldValue.increment(-1),
      'releasedBooking': bookingCode,
    });
  }

  Future<void> _releaseNights(
    Transaction transaction,
    Map<String, dynamic> booking,
    String bookingCode,
  ) async {
    final stayId = (booking['stay'] as Map)['id'] as String;
    final roomIndex = booking['roomIndex'] as int;
    final availabilityRef = _availability(stayId, roomIndex);
    final availability = (await transaction.get(availabilityRef)).data();
    final booked = readDayCounts(availability?['booked']);
    // Nights that have already passed are not released: they no longer matter
    // for availability and are removed by AvailabilityRepository.pruneStay.
    final today = pakistanTodayNumber();
    final days = dayRange(
      booking['checkInDay'] as int,
      booking['nights'] as int,
    ).where((day) => day >= today).toList();
    if (days.any((day) => (booked['$day'] ?? 0) < 1)) {
      throw const BookingServiceException(
        'Availability needs to be reconciled. Contact BookMe.',
      );
    }
    transaction.set(availabilityRef, {
      'stayId': stayId,
      'roomIndex': roomIndex,
      'booked': shiftDayCounts(booked, remove: days),
      'blocked': readDayCounts(availability?['blocked']),
      'lastBooking': bookingCode,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  void _notifyBoth(
    Transaction transaction,
    Map<String, dynamic> booking,
    String bookingCode,
    String title, {
    String detail = '',
  }) {
    final message = '${(booking['stay'] as Map)['name']} · $bookingCode$detail';
    for (final recipient in {
      booking['userId'] as String,
      if (booking['hostId'] is String) booking['hostId'] as String,
    }) {
      writeNotification(
        transaction,
        _db,
        uid: recipient,
        title: title,
        message: message,
        refType: 'booking',
        refId: bookingCode,
      );
    }
  }

  /// Guest only, before the check-in day, for stays of up to
  /// [maxRescheduleNights] nights.
  Future<void> reschedule(String bookingCode, DateTimeRangeInput dates) {
    final uid = requireUid();
    final newNights = dates.nights;
    final newStart = dayNumber(dates.start);
    final today = pakistanTodayNumber();
    if (newStart < today || newStart > today + 365) {
      throw const BookingServiceException(
        'Choose a check-in within the next year.',
      );
    }
    if (newNights < 1 || newNights > maxBookingNights) {
      throw const BookingServiceException(
        'A reservation can be 1 to 14 nights.',
      );
    }
    final ref = _bookings.doc(bookingCode);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final booking = (await transaction.get(ref)).data();
        if (booking == null || booking['userId'] != uid) {
          throw const BookingServiceException('Reservation not found.');
        }
        final oldStart = booking['checkInDay'] as int;
        final oldNights = booking['nights'] as int;
        if (booking['status'] != 'confirmed' ||
            pakistanTodayNumber() >= oldStart) {
          throw const BookingServiceException(
            'This reservation cannot be changed.',
          );
        }
        if (oldStart == newStart && oldNights == newNights) return;
        if (oldNights > maxRescheduleNights ||
            newNights > maxRescheduleNights) {
          throw const BookingServiceException(
            'Stays longer than 7 nights cannot be rescheduled. '
            'Cancel this reservation and book again.',
          );
        }
        final stayId = (booking['stay'] as Map)['id'] as String;
        final roomIndex = booking['roomIndex'] as int;
        final stayDoc = await transaction.get(
          _db.collection('stays').doc(stayId),
        );
        final profile = (await transaction.get(_user(uid))).data();
        final stay = stayDoc.data();
        final rooms = stay?['rooms'] as List? ?? const [];
        if (stay == null ||
            stay['approval'] != 'published' ||
            roomIndex >= rooms.length) {
          throw const BookingServiceException(
            'This room is no longer accepting changes.',
          );
        }
        final beds = ((rooms[roomIndex] as Map)['bedsAvailable'] as num)
            .toInt();

        final availabilityRef = _availability(stayId, roomIndex);
        final availability = (await transaction.get(availabilityRef)).data();
        final released = shiftDayCounts(
          readDayCounts(availability?['booked']),
          remove: dayRange(oldStart, oldNights),
        );
        final blocked = readDayCounts(availability?['blocked']);
        final oldDays = dayRange(oldStart, oldNights).toSet();
        final newDays = dayRange(newStart, newNights);
        for (final day in newDays.where((day) => !oldDays.contains(day))) {
          if ((released['$day'] ?? 0) + (blocked['$day'] ?? 0) >= beds) {
            throw BookingServiceException(
              'This room is unavailable for ${dayLabel(day)}. '
              'Try different dates.',
            );
          }
        }
        final price = calculateBookingPrice(
          roomPrice: ((booking['room'] as Map)['pricePerNight'] as num).round(),
          nights: newNights,
          isStudentVerified:
              profile?['studentStatus'] ==
              StudentVerificationStatus.verified.index,
        );

        transaction.set(availabilityRef, {
          'stayId': stayId,
          'roomIndex': roomIndex,
          'booked': shiftDayCounts(
            readDayCounts(availability?['booked']),
            remove: dayRange(oldStart, oldNights),
            add: newDays,
          ),
          'blocked': blocked,
          'lastBooking': bookingCode,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.update(ref, {
          'checkIn': dateKey(dates.start),
          'checkOut': dateKey(dates.end),
          'checkInDay': newStart,
          'nights': newNights,
          'roomSubtotal': price.roomSubtotal,
          'studentDiscount': price.studentDiscount,
          'totalAmount': price.total,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _notifyBoth(
          transaction,
          booking,
          bookingCode,
          'Reservation dates changed',
        );
      }),
    );
  }

  /// Host or admin: check the guest in, or complete the stay.
  Future<void> updateTripStatus(String bookingCode, BookingStatus status) {
    if (status != BookingStatus.checkedIn &&
        status != BookingStatus.completed) {
      throw const BookingServiceException('Invalid booking status.');
    }
    final uid = requireUid();
    final isAdmin = AuthService().isAdmin;
    final ref = _bookings.doc(bookingCode);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final booking = (await transaction.get(ref)).data();
        if (booking == null || (booking['hostId'] != uid && !isAdmin)) {
          throw const BookingServiceException('Reservation not found.');
        }
        if (booking['status'] == status.name) return;
        final today = pakistanTodayNumber();
        final start = booking['checkInDay'] as int;
        final end = start + (booking['nights'] as int);
        final canCheckIn =
            status == BookingStatus.checkedIn &&
            booking['status'] == 'confirmed' &&
            today >= start &&
            today < end;
        final canComplete =
            status == BookingStatus.completed &&
            booking['status'] == 'checkedIn' &&
            today >= end &&
            booking['paymentStatus'] == 'paidAtProperty';
        if (!canCheckIn && !canComplete) {
          throw const BookingServiceException(
            'This action is unavailable for the current reservation dates or status.',
          );
        }
        transaction.update(ref, {'status': status.name});
        if (status == BookingStatus.completed) {
          _giveSlotBack(transaction, booking, bookingCode);
        }
        writeNotification(
          transaction,
          _db,
          uid: booking['userId'] as String,
          title: status == BookingStatus.checkedIn
              ? 'Checked in'
              : 'Stay completed',
          message: '${(booking['stay'] as Map)['name']}',
          refType: 'booking',
          refId: bookingCode,
        );
      }),
    );
  }

  /// Host or admin: the property received payment from a checked-in guest.
  Future<void> recordPayment(String bookingCode) {
    final uid = requireUid();
    final isAdmin = AuthService().isAdmin;
    final ref = _bookings.doc(bookingCode);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final booking = (await transaction.get(ref)).data();
        if (booking == null || (booking['hostId'] != uid && !isAdmin)) {
          throw const BookingServiceException('Reservation not found.');
        }
        if (booking['paymentStatus'] == 'paidAtProperty') return;
        if (booking['status'] != 'checkedIn' ||
            booking['paymentStatus'] != 'dueAtProperty') {
          throw const BookingServiceException(
            'Payment can be recorded after check-in.',
          );
        }
        transaction.update(ref, {
          'paymentStatus': 'paidAtProperty',
          'paidAt': FieldValue.serverTimestamp(),
          'paidRecordedBy': uid,
        });
        writeNotification(
          transaction,
          _db,
          uid: booking['userId'] as String,
          title: 'Payment received',
          message: 'The property recorded your payment for $bookingCode.',
          refType: 'booking',
          refId: bookingCode,
        );
      }),
    );
  }

  /// Guest of a completed booking: one review per booking.
  Future<void> submitReview(String bookingCode, int rating, String comment) {
    final uid = requireUid();
    final text = comment.trim();
    if (rating < 1 || rating > 5) {
      throw const BookingServiceException('Rating must be between 1 and 5.');
    }
    if (text.isEmpty || text.length > 1000) {
      throw const BookingServiceException(
        'Review must be between 1 and 1000 characters.',
      );
    }
    final ref = _bookings.doc(bookingCode);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final trip = (await transaction.get(ref)).data();
        if (trip == null ||
            trip['userId'] != uid ||
            trip['status'] != 'completed') {
          throw const BookingServiceException(
            'Reviews are available after a completed stay.',
          );
        }
        if (trip['reviewSubmitted'] == true) return;
        final stayRef = _db
            .collection('stays')
            .doc((trip['stay'] as Map)['id'] as String);
        final stay = (await transaction.get(stayRef)).data();
        if (stay == null) {
          throw const BookingServiceException('Listing not found.');
        }
        final count = ((stay['reviewCount'] as num?)?.toInt() ?? 0) + 1;
        final previousSum =
            (stay['ratingSum'] as num?)?.toInt() ??
            (((stay['rating'] as num?) ?? 0) * (count - 1)).toInt();
        final sum = previousSum + rating;
        final entry = {
          'id': bookingCode,
          'userId': uid,
          'userName': (trip['guestName'] as String)
              .trim()
              .split(RegExp(r'\s+'))
              .first,
          'rating': rating,
          'comment': text,
          'date': dateKey(pakistanToday()),
          'hidden': false,
        };
        transaction.set(stayRef.collection('reviews').doc(bookingCode), entry);
        transaction.update(stayRef, {
          'reviewCount': count,
          'ratingSum': sum,
          'rating': sum / count,
          'reviews': [
            entry,
            ...(stay['reviews'] as List? ?? const []),
          ].take(12).toList(),
        });
        transaction.update(ref, {'reviewSubmitted': true});
      }),
    );
  }
}
