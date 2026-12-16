import 'package:cloud_firestore/cloud_firestore.dart';

import 'database_service.dart' show BookingServiceException;
import 'repository_support.dart';

/// Admin decisions. An account is an admin when admins/{uid} exists; the
/// security rules enforce that, these methods only give clear messages.
class AdminRepository {
  AdminRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// [decision] is 'published', 'rejected' or 'archived'.
  Future<void> decideListing(String listingId, String decision) {
    final uid = requireUid();
    if (!const ['published', 'rejected', 'archived'].contains(decision)) {
      throw const BookingServiceException('Choose a valid listing decision.');
    }
    final ref = _db.collection('stays').doc(listingId);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final stay = (await transaction.get(ref)).data();
        if (stay == null) {
          throw const BookingServiceException('Listing not found.');
        }
        final approval = stay['approval'];
        if (approval == decision) return;
        if ((decision == 'archived' && approval != 'published') ||
            (decision != 'archived' && approval != 'pending')) {
          throw const BookingServiceException(
            'This listing has already been reviewed.',
          );
        }
        transaction.update(ref, {
          'approval': decision,
          'reviewedAt': FieldValue.serverTimestamp(),
          'reviewedBy': uid,
        });
        writeNotification(
          transaction,
          _db,
          uid: stay['hostId'] as String,
          title: 'Listing $decision',
          message: '${stay['name']}',
          refType: 'stay',
          refId: listingId,
        );
      }),
    );
  }

  Future<void> decideVerification(String userId, {required bool approve}) {
    final uid = requireUid();
    final status = approve ? 'verified' : 'rejected';
    final ref = _db.collection('student_verifications').doc(userId);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final request = (await transaction.get(ref)).data();
        if (request?['status'] == status) return;
        if (request?['status'] != 'pending') {
          throw const BookingServiceException(
            'This request is no longer pending.',
          );
        }
        transaction.update(ref, {
          'status': status,
          'reviewedBy': uid,
          'reviewedAt': FieldValue.serverTimestamp(),
        });
        transaction.update(_db.collection('users').doc(userId), {
          'studentStatus': approve ? 2 : 3,
        });
        writeNotification(
          transaction,
          _db,
          uid: userId,
          title: 'Student verification $status',
          message: '${request!['university']}',
          refType: 'verification',
          refId: userId,
        );
      }),
    );
  }
}

/// Blocks and unblocks accounts (blocked_users/{uid}; see firestore.rules).
extension ReviewModeration on AdminRepository {
  /// Hides or restores one review. A hidden review no longer counts towards
  /// the listing's rating. firestore.rules checks the rating figures.
  Future<void> setReviewHidden(
    String stayId,
    String reviewId, {
    required bool hidden,
  }) {
    requireUid();
    final db = FirebaseFirestore.instance;
    final stayRef = db.collection('stays').doc(stayId);
    final reviewRef = stayRef.collection('reviews').doc(reviewId);
    return guardWrite(
      () => db.runTransaction((transaction) async {
        final stay = (await transaction.get(stayRef)).data();
        final review = (await transaction.get(reviewRef)).data();
        if (stay == null || review == null) {
          throw const BookingServiceException('Review not found.');
        }
        if ((review['hidden'] == true) == hidden) return;
        final delta = hidden ? -1 : 1;
        final count = ((stay['reviewCount'] as num?)?.toInt() ?? 0) + delta;
        final sum =
            ((stay['ratingSum'] as num?)?.toInt() ?? 0) +
            delta * (review['rating'] as num).toInt();
        if (count < 0 || sum < 0) {
          throw const BookingServiceException(
            'The rating figures do not add up. Contact BookMe.',
          );
        }
        transaction.update(reviewRef, {'hidden': hidden});
        transaction.update(stayRef, {
          'reviewCount': count,
          'ratingSum': sum,
          'rating': count == 0 ? 0 : sum / count,
          'moderatedReview': reviewId,
          'reviews': [
            for (final entry in (stay['reviews'] as List? ?? const []))
              entry is Map && entry['id'] == reviewId
                  ? {...entry, 'hidden': hidden}
                  : entry,
          ],
        });
      }),
    );
  }
}

extension AdminBlocking on AdminRepository {
  Future<void> blockUser(String userId, {String reason = ''}) {
    final uid = requireUid();
    final text = reason.trim();
    if (text.length > 200) {
      throw const BookingServiceException(
        'Reason can be up to 200 characters.',
      );
    }
    return guardWrite(
      () => FirebaseFirestore.instance
          .collection('blocked_users')
          .doc(userId)
          .set({
            'blockedBy': uid,
            'blockedAt': FieldValue.serverTimestamp(),
            if (text.isNotEmpty) 'reason': text,
          }),
    );
  }

  Future<void> unblockUser(String userId) => guardWrite(
    () => FirebaseFirestore.instance
        .collection('blocked_users')
        .doc(userId)
        .delete(),
  );
}

/// Student verification requests made by the signed-in account.
class VerificationRepository {
  VerificationRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<void> submitVerification({
    required String university,
    required String studentEmail,
    required String idNumber,
  }) {
    final uid = requireUid();
    requireVerifiedEmail('request student verification');
    final school = university.trim();
    final id = idNumber.trim();
    final email = studentEmail.trim();
    if (school.isEmpty || school.length > 160) {
      throw const BookingServiceException(
        'Institution must be between 1 and 160 characters.',
      );
    }
    if (id.isEmpty || id.length > 100) {
      throw const BookingServiceException(
        'Student ID must be between 1 and 100 characters.',
      );
    }
    if (email.length > 180 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      throw const BookingServiceException('Enter a valid institutional email.');
    }
    final requestRef = _db.collection('student_verifications').doc(uid);
    final userRef = _db.collection('users').doc(uid);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final request = (await transaction.get(requestRef)).data();
        final profile = (await transaction.get(userRef)).data();
        if (profile == null) {
          throw const BookingServiceException(
            'Complete your account profile first.',
          );
        }
        if (profile['studentStatus'] == 2) return;
        if (request?['status'] == 'pending') return;
        transaction.set(requestRef, {
          'userId': uid,
          'university': school,
          'idNumber': id,
          'studentEmail': email,
          'name': profile['name'],
          'status': 'pending',
          'submittedAt': FieldValue.serverTimestamp(),
        });
        transaction.update(userRef, {'studentStatus': 1, 'university': school});
      }),
    );
  }
}
