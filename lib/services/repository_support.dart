import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/booking_dates.dart';
import 'database_service.dart' show BookingServiceException;

/// The signed-in user's id, or a friendly error.
String requireUid() {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    throw const BookingServiceException('Sign in to continue.');
  }
  return user.uid;
}

void requireVerifiedEmail(String action) {
  if (FirebaseAuth.instance.currentUser?.emailVerified != true) {
    throw BookingServiceException(
      'Verify your email address before you $action. '
      'Open your profile to resend the email.',
    );
  }
}

/// Runs a Firestore write and turns Firestore failures into friendly errors.
/// The detailed reasons (unavailable room, wrong dates...) are checked by the
/// repositories before writing; a permission-denied result here means the
/// security rules rejected something the client checks did not foresee.
Future<T> guardWrite<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied' && await _isBlocked()) {
      throw const BookingServiceException(
        'This account has been restricted. Contact BookMe support.',
      );
    }
    throw BookingServiceException(switch (error.code) {
      'permission-denied' =>
        'BookMe could not accept this change. Check that your email is '
            'verified, wait a few seconds and try again.',
      'unavailable' || 'deadline-exceeded' =>
        'Could not connect to BookMe. Check your connection.',
      'aborted' || 'resource-exhausted' =>
        'BookMe is busy right now. Try again in a moment.',
      _ => 'BookMe could not complete the request. Try again.',
    });
  }
}

Future<bool> _isBlocked() async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return false;
  try {
    final doc = await FirebaseFirestore.instance
        .collection('blocked_users')
        .doc(uid)
        .get();
    return doc.exists;
  } on FirebaseException {
    return false;
  }
}

/// Throttle used by firestore.rules (users/{uid}.lastActionAt, 20 seconds).
void requireNoRecentAction(Map<String, dynamic>? profile) {
  final last = profile?['lastActionAt'];
  if (last is Timestamp &&
      DateTime.now().difference(last.toDate()) < const Duration(seconds: 20)) {
    throw const BookingServiceException(
      'Please wait a few seconds before trying again.',
    );
  }
}

/// A notification written inside the transaction that causes it. [refType] is
/// 'booking', 'stay' or 'verification'; firestore.rules checks that both the
/// writer and the recipient belong to the thing it refers to.
void writeNotification(
  Transaction transaction,
  FirebaseFirestore db, {
  required String uid,
  required String title,
  required String message,
  required String refType,
  required String refId,
}) {
  transaction.set(
    db.collection('users').doc(uid).collection('notifications').doc(),
    {
      'title': title,
      'message': message,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
      'ref': {'type': refType, 'id': refId},
    },
  );
}

/// Reads availability counts (day number as a string -> count).
Map<String, int> readDayCounts(Object? raw) {
  final counts = <String, int>{};
  if (raw is Map) {
    raw.forEach((key, value) {
      if (value is num && value > 0) counts[key.toString()] = value.toInt();
    });
  }
  return counts;
}

/// Applies `+1` to [add] days and `-1` to [remove] days, dropping zero counts.
Map<String, int> shiftDayCounts(
  Map<String, int> counts, {
  Iterable<int> remove = const [],
  Iterable<int> add = const [],
}) {
  final next = Map<String, int>.of(counts);
  for (final day in remove) {
    final key = '$day';
    final value = (next[key] ?? 0) - 1;
    if (value <= 0) {
      next.remove(key);
    } else {
      next[key] = value;
    }
  }
  for (final day in add) {
    next['$day'] = (next['$day'] ?? 0) + 1;
  }
  return next;
}

List<int> dayRange(int start, int nights) => [
  for (var offset = 0; offset < nights; offset++) start + offset,
];

String dayLabel(int day) => displayDate(dateFromDayNumber(day));
