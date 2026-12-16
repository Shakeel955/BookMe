import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/stay_model.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'profile/student_verification_screen.dart';
import 'stay_details/stay_detail_screen.dart';
import 'trips/trip_detail_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

/// Opens the trip, listing or request that a notification refers to.
Future<void> openNotificationTarget(NotificationTarget target) async {
  final navigator = navigatorKey.currentState;
  final uid = AuthService().currentUser?.id;
  if (navigator == null || uid == null) return;
  final db = FirebaseFirestore.instance;
  try {
    switch (target.type) {
      case 'booking':
        final booking = await db.collection('bookings').doc(target.id).get();
        final data = booking.data();
        if (data == null) return;
        navigator.push(
          MaterialPageRoute(
            builder: (_) => TripDetailScreen(
              bookingCode: target.id,
              operatorMode: data['hostId'] == uid,
            ),
          ),
        );
      case 'stay':
        final stay = await db.collection('stays').doc(target.id).get();
        final data = stay.data();
        if (data == null) return;
        navigator.push(
          MaterialPageRoute(
            builder: (_) => StayDetailScreen(
              stay: StayModel.fromMap({...data, 'id': stay.id}),
              allowReservation: false,
            ),
          ),
        );
      case 'verification':
        navigator.push(
          MaterialPageRoute(builder: (_) => const StudentVerificationScreen()),
        );
    }
  } on FirebaseException {
    // The target is gone or no longer visible to this account.
  }
}
