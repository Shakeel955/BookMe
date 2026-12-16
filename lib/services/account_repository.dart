import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/booking_dates.dart';
import 'auth_service.dart';
import 'booking_repository.dart';
import 'database_service.dart' show BookingServiceException;
import 'repository_support.dart';

/// Deletes the signed-in account and everything the app stored for it.
/// Every step is safe to repeat, so a failed attempt can simply be retried.
class AccountRepository {
  AccountRepository({FirebaseFirestore? firestore, BookingRepository? bookings})
    : _db = firestore ?? FirebaseFirestore.instance,
      _bookings = bookings ?? BookingRepository();

  final FirebaseFirestore _db;
  final BookingRepository _bookings;

  static const _hostClosedReason = 'The host closed their BookMe account.';

  Future<void> deleteAccount(String password) async {
    final account = FirebaseAuth.instance.currentUser;
    final email = account?.email;
    if (account == null || email == null) {
      throw const BookingServiceException('Sign in to continue.');
    }
    if (AuthService().isAdmin) {
      throw const BookingServiceException(
        'Administrator accounts cannot be deleted in the app. '
        'Remove the admin access first.',
      );
    }
    try {
      await account.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthException catch (error) {
      throw BookingServiceException(
        error.code == 'too-many-requests'
            ? 'Too many attempts. Try again in a few minutes.'
            : 'The password is incorrect.',
      );
    }
    final uid = account.uid;
    final today = pakistanTodayNumber();

    await guardWrite(() async {
      // 1. Cancel the account's future stays so the rooms are released.
      final guestBookings = await _db
          .collection('bookings')
          .where('userId', isEqualTo: uid)
          .get();
      for (final booking in guestBookings.docs) {
        final data = booking.data();
        if (data['status'] == 'confirmed' &&
            (data['checkInDay'] as num) > today) {
          await _bookings.cancel(booking.id);
        }
      }

      // 2. Hosts: cancel upcoming guests (with a reason) and archive listings.
      final hostBookings = await _db
          .collection('bookings')
          .where('hostId', isEqualTo: uid)
          .where('status', isEqualTo: 'confirmed')
          .get();
      for (final booking in hostBookings.docs) {
        if ((booking.data()['checkInDay'] as num) >= today) {
          await _bookings.cancel(booking.id, reason: _hostClosedReason);
        }
      }
      final listings = await _db
          .collection('stays')
          .where('hostId', isEqualTo: uid)
          .get();
      await _commitInChunks([
        for (final stay in listings.docs)
          if (stay.data()['approval'] != 'archived')
            (batch) => batch.update(stay.reference, {'approval': 'archived'}),
      ]);

      final photos = await _db
          .collection('stay_photos')
          .where('hostId', isEqualTo: uid)
          .get();
      await _commitInChunks([
        for (final photo in photos.docs)
          (batch) => batch.delete(photo.reference),
      ]);

      // 3. Keep the booking history for the property but remove the guest.
      final history = await _db
          .collection('bookings')
          .where('userId', isEqualTo: uid)
          .get();
      await _commitInChunks([
        for (final booking in history.docs)
          if (booking.data()['guestName'] != 'Deleted user' ||
              booking.data()['guestPhone'] != '')
            (batch) => batch.update(booking.reference, {
              'guestName': 'Deleted user',
              'guestPhone': '',
            }),
      ]);

      // 4. Remove the account's own documents; the profile goes last.
      final userRef = _db.collection('users').doc(uid);
      for (final name in const ['saved', 'notifications']) {
        final documents = await userRef.collection(name).get();
        await _commitInChunks([
          for (final document in documents.docs)
            (batch) => batch.delete(document.reference),
        ]);
      }
      await _db.collection('student_verifications').doc(uid).delete();
      await userRef.delete();
    });

    await account.delete();
    await AuthService().closeAfterAccountDeletion();
  }

  Future<void> _commitInChunks(
    List<void Function(WriteBatch batch)> writes,
  ) async {
    for (var start = 0; start < writes.length; start += 400) {
      final batch = _db.batch();
      for (final write in writes.skip(start).take(400)) {
        write(batch);
      }
      await batch.commit();
    }
  }
}
