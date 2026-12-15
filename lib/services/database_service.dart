import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

import '../firebase_options.dart';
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

  Stream<List<StayModel>> watchStays() => _stays
      .where('approval', isEqualTo: 'published')
      .snapshots()
      .map(_stayList);

  Stream<List<StayModel>> watchHostStays() =>
      _stays.where('hostId', isEqualTo: _uid).snapshots().map(_stayList);

  Stream<List<StayModel>> watchAdminStays() =>
      _stays.snapshots().map(_stayList);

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
  }) {
    final query = admin
        ? _bookings
        : _bookings.where(host ? 'hostId' : 'userId', isEqualTo: _uid);
    return query.snapshots().map(
      (snapshot) => snapshot.docs.map((doc) => _booking(doc)).toList()
        ..sort((left, right) => right.bookingDate.compareTo(left.bookingDate)),
    );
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

  Future<BookingModel> reserve({
    required String bookingCode,
    required String stayId,
    required String roomId,
    required DateTimeRangeInput dates,
    required int guests,
    required String guestName,
    required String guestPhone,
  }) async {
    await perform('reserve', {
      'bookingCode': bookingCode,
      'stayId': stayId,
      'roomId': roomId,
      ...dates.toMap(),
      'guestCount': guests,
      'guestName': guestName,
      'guestPhone': guestPhone,
    });
    final doc = await _bookings
        .doc(bookingCode)
        .get(const GetOptions(source: Source.server));
    return _booking(doc);
  }

  Future<void> cancel(String bookingCode) =>
      perform('cancel', {'bookingCode': bookingCode});

  Future<void> reschedule(String bookingCode, DateTimeRangeInput dates) =>
      perform('reschedule', {'bookingCode': bookingCode, ...dates.toMap()});

  Future<void> updateTripStatus(String bookingCode, BookingStatus status) =>
      perform('updateTripStatus', {
        'bookingCode': bookingCode,
        'status': status.name,
      });

  Future<void> submitReview(String bookingCode, int rating, String comment) =>
      perform('review', {
        'bookingCode': bookingCode,
        'rating': rating,
        'comment': comment,
      });

  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotifications() =>
      _accountCollection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();

  Future<void> markNoticeRead(String noticeId) async =>
      _accountCollection('notifications').doc(noticeId).update({'read': true});

  Stream<QuerySnapshot<Map<String, dynamic>>> watchPendingVerifications() => _db
      .collection('student_verifications')
      .where('status', isEqualTo: 'pending')
      .snapshots();

  Stream<List<UserModel>> watchAdminAccounts() => _db
      .collection('users')
      .orderBy('name')
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map((doc) => UserModel.fromMap(doc.data())).toList(),
      );

  Future<void> perform(String action, Map<String, Object?> fields) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) {
      throw const BookingServiceException('Sign in to continue.');
    }
    final project = Firebase.app().options.projectId;
    const region = FirebaseBootstrap.functionsRegion;
    const host = FirebaseBootstrap.emulatorHost;
    final uri = host.isEmpty
        ? Uri.https('$region-$project.cloudfunctions.net', '/bookMe')
        : Uri(
            scheme: 'http',
            host: host,
            port: 5001,
            path: '/$project/$region/bookMe',
          );

    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'data': {...fields, 'action': action},
            }),
          )
          .timeout(const Duration(seconds: 35));

      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map && body['error'] is Map) {
        final error = body['error'] as Map;
        final message = error['status'] == 'INTERNAL' ? null : error['message'];
        throw BookingServiceException(
          message is String && message.isNotEmpty
              ? message
              : 'BookMe could not complete the request. Try again.',
        );
      }
      if (response.statusCode != 200 ||
          body is! Map ||
          !body.containsKey('result')) {
        throw const BookingServiceException(
          'BookMe could not complete the request. Try again.',
        );
      }
    } on TimeoutException {
      throw const BookingServiceException(
        'The connection timed out. You can safely retry.',
      );
    } on FormatException {
      throw const BookingServiceException(
        'The BookMe server is unavailable. Try again later.',
      );
    } on http.ClientException {
      throw const BookingServiceException(
        'Could not connect to BookMe. Check your connection.',
      );
    }
  }
}

String describeError(Object error) {
  if (error is BookingServiceException) return error.message;
  if (error is FirebaseException && error.code == 'permission-denied') {
    return 'You do not have permission to complete this action.';
  }
  return 'Could not load or save your data. Try again.';
}
