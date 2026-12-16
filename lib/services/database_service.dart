import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/booking_model.dart';
import '../models/stay_model.dart';
import '../models/user_model.dart';
import '../utils/booking_dates.dart';

class BookingServiceException implements Exception {
  final String message;
  const BookingServiceException(this.message);

  @override
  String toString() => message;
}

class DatabaseService {
  /// Rows per page in admin and booking lists.
  static const pageSize = 30;

  final _db = FirebaseFirestore.instance;

  String get _uid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const BookingServiceException('Sign in to continue.');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _stays =>
      _db.collection('stays');
  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');

  CollectionReference<Map<String, dynamic>> _accountCollection(String name) =>
      _db.collection('users').doc(_uid).collection(name);

  String newBookingCode() => 'BM-${_bookings.doc().id}';
  String newListingId() => _stays.doc().id;

  /// Published listings, a page at a time (name order), so a session reads a
  /// bounded number of documents however large the catalogue grows.
  Stream<List<StayModel>> watchStays({int limit = pageSize}) => _stays
      .where('approval', isEqualTo: 'published')
      .orderBy('name')
      .limit(limit)
      .snapshots()
      .map(_stayList);

  Stream<List<StayModel>> watchHostStays() =>
      _stays.where('hostId', isEqualTo: _uid).snapshots().map(_stayList);

  /// Admin lists are paged: [limit] grows by one page each time the admin
  /// taps "Load more", which keeps reads inside the free daily quota.
  Stream<List<StayModel>> watchAdminStays({int limit = pageSize}) =>
      _stays.orderBy('name').limit(limit).snapshots().map(_stayList);

  List<StayModel> _stayList(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs
        .map((doc) => StayModel.fromMap({...doc.data(), 'id': doc.id}))
        .toList()
      ..sort(
        (left, right) =>
            left.name.toLowerCase().compareTo(right.name.toLowerCase()),
      );
  }

  Stream<Set<String>> watchSavedIds() =>
      _accountCollection('saved')
          .snapshots()
          .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet());

  Future<void> setSaved(String stayId, bool saved) async {
    final ref = _accountCollection('saved').doc(stayId);
    if (saved) {
      await _db.runTransaction((transaction) async {
        if (!(await transaction.get(ref)).exists) {
          transaction.set(ref, {'savedAt': FieldValue.serverTimestamp()});
        }
      });
    } else {
      await ref.delete();
    }
  }

  Stream<List<BookingModel>> watchBookings({
    bool host = false,
    bool admin = false,
    int limit = pageSize,
  }) {
    final query = admin
        ? _bookings
        : _bookings.where(host ? 'hostId' : 'userId', isEqualTo: _uid);
    return query
        .orderBy('bookingDate', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) => _booking(doc)).toList()
            ..sort(
              (left, right) => right.bookingDate.compareTo(left.bookingDate),
            ),
        );
  }

  /// Reservations that need the host (or an admin) to act: confirmed ones
  /// whose check-in day has passed (mark no-show) and checked-in ones whose
  /// stay has ended (record payment / complete). At most 20 of each.
  Stream<List<BookingModel>> watchNeedsAttention({bool admin = false}) {
    final today = pakistanTodayNumber();
    Query<Map<String, dynamic>> open(String status) {
      final base = admin
          ? _bookings
          : _bookings.where('hostId', isEqualTo: _uid);
      return base
          .where('status', isEqualTo: status)
          .where('checkInDay', isLessThan: today)
          .limit(20);
    }

    final late = StreamController<List<BookingModel>>();
    var confirmed = <BookingModel>[];
    var checkedIn = <BookingModel>[];
    void emit() => late.add([
      ...confirmed,
      ...checkedIn.where(
        (b) => !calendarDate(b.checkOut).isAfter(pakistanToday()),
      ),
    ]);
    final subscriptions = [
      open('confirmed').snapshots().listen((snapshot) {
        confirmed = snapshot.docs.map(_booking).toList();
        emit();
      }, onError: late.addError),
      open('checkedIn').snapshots().listen((snapshot) {
        checkedIn = snapshot.docs.map(_booking).toList();
        emit();
      }, onError: late.addError),
    ];
    late.onCancel = () {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    };
    return late.stream;
  }

  Stream<BookingModel> watchBooking(String code) =>
      _bookings.doc(code).snapshots().map(_booking);

  BookingModel _booking(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw const BookingServiceException('Reservation not found.');
    }
    return BookingModel.fromMap({...data, 'bookingCode': doc.id});
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotifications() =>
      _accountCollection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();

  Future<void> markNoticeRead(String noticeId) async =>
      _accountCollection('notifications').doc(noticeId).update({'read': true});

  Future<void> markAllNoticesRead() async {
    final unread = await _accountCollection('notifications')
        .where('read', isEqualTo: false)
        .limit(200)
        .get();
    if (unread.docs.isEmpty) return;
    final batch = _db.batch();
    for (final notice in unread.docs) {
      batch.update(notice.reference, {'read': true});
    }
    await batch.commit();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchPendingVerifications({
    int limit = pageSize,
  }) => _db
      .collection('student_verifications')
      .where('status', isEqualTo: 'pending')
      .limit(limit)
      .snapshots();

  /// Latest reviews of one listing, hidden ones included (admin only).
  Stream<QuerySnapshot<Map<String, dynamic>>> watchReviews(String stayId) => _db
      .collection('stays')
      .doc(stayId)
      .collection('reviews')
      .orderBy('date', descending: true)
      .limit(50)
      .snapshots();

  /// Ids of the accounts an admin has blocked (admin only).
  Stream<Map<String, String>> watchBlockedUsers() => _db
      .collection('blocked_users')
      .limit(200)
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: doc.data()['reason'] as String? ?? '',
        },
      );

  Stream<List<UserModel>> watchAdminAccounts({int limit = pageSize}) => _db
      .collection('users')
      .orderBy('name')
      .limit(limit)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => UserModel.fromMap(doc.data())).toList(),
      );
}

String describeError(Object error) {
  if (error is BookingServiceException) return error.message;
  if (error is FirebaseException && error.code == 'permission-denied') {
    return 'You do not have permission to complete this action.';
  }
  return 'Could not load or save your data. Try again.';
}
