import 'package:cloud_firestore/cloud_firestore.dart';

import 'database_service.dart' show BookingServiceException;
import 'photo_service.dart';
import 'repository_support.dart';

class ListingRoomInput {
  final String name;
  final int pricePerNight;
  final int bedsAvailable;
  final int guestCapacity;
  const ListingRoomInput({
    required this.name,
    required this.pricePerNight,
    required this.bedsAvailable,
    required this.guestCapacity,
  });
}

/// One photo of a listing: a reference that is already saved (an HTTPS link
/// or "fs:{id}") or a new upload that is saved with the listing.
class ListingPhoto {
  final String? reference;
  final ProcessedPhoto? upload;
  const ListingPhoto.saved(String this.reference) : upload = null;
  const ListingPhoto.upload(ProcessedPhoto this.upload) : reference = null;
}

/// Host actions on listings.
class ListingRepository {
  ListingRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  String newListingId() => _db.collection('stays').doc().id;

  static String _text(
    String value,
    String label,
    int max, {
    bool optional = false,
  }) {
    final cleaned = value.trim();
    if ((!optional && cleaned.isEmpty) || cleaned.length > max) {
      throw BookingServiceException(
        '$label must be between ${optional ? 0 : 1} and $max characters.',
      );
    }
    return cleaned;
  }

  static int _integer(int value, String label, int min, int max) {
    if (value < min || value > max) {
      throw BookingServiceException('$label must be between $min and $max.');
    }
    return value;
  }

  static List<String> _amenityList(String amenities) =>
      _text(amenities, 'Amenities', 500, optional: true)
          .split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .take(20)
          .toList();

  static List<String> _ruleList(String houseRules) =>
      _text(houseRules, 'House rules', 500, optional: true)
          .split('\n')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .take(20)
          .toList();

  static const _types = ['Hostel', 'Hotel', 'Guest House'];

  static void _checkCommon(String type, List<ListingPhoto> photos) {
    if (!_types.contains(type)) {
      throw const BookingServiceException('Pick a supported property type.');
    }
    if (photos.isEmpty || photos.length > 8) {
      throw const BookingServiceException('Add between 1 and 8 photos.');
    }
  }

  /// Turns the photos into the saved list and the documents to create:
  /// new uploads get a fresh id and are listed as "fs:{id}".
  (List<String>, Map<String, ProcessedPhoto>) _resolvePhotos(
    List<ListingPhoto> photos,
  ) {
    final references = <String>[];
    final uploads = <String, ProcessedPhoto>{};
    for (final photo in photos) {
      final upload = photo.upload;
      if (upload != null) {
        final id = _db.collection('stay_photos').doc().id;
        uploads[id] = upload;
        references.add('fs:$id');
      } else {
        final reference = photo.reference!;
        references.add(
          reference.startsWith('fs:')
              ? reference
              : _photoLink(_text(reference, 'Photo link', 1000)),
        );
      }
    }
    return (references, uploads);
  }

  void _writePhotos(
    Transaction transaction,
    String stayId,
    String uid,
    Map<String, ProcessedPhoto> uploads,
  ) {
    uploads.forEach((id, photo) {
      transaction.set(_db.collection('stay_photos').doc(id), {
        'hostId': uid,
        'stayId': stayId,
        'data': Blob(photo.bytes),
        'contentType': 'image/jpeg',
        'width': photo.width,
        'height': photo.height,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Map<String, Object?> _roomMap(
    ListingRoomInput room,
    String id, [
    Map<String, dynamic>? existing,
  ]) => {
    ...?existing,
    'id': id,
    'name': _text(room.name, 'Room name', 100),
    'pricePerNight': _integer(room.pricePerNight, 'Nightly price', 1, 1000000),
    'bedsAvailable': _integer(room.bedsAvailable, 'Bookable units', 1, 500),
    'guestCapacity': _integer(room.guestCapacity, 'Guests per unit', 1, 20),
    'capacityInfo': room.guestCapacity == 1
        ? '1 guest per unit'
        : '${room.guestCapacity} guests per unit',
    'features': existing?['features'] ?? <String>[],
  };

  /// Creates a pending listing and marks the account as a host.
  Future<void> submitListing({
    required String listingId,
    required String name,
    required String type,
    required String area,
    required String city,
    required String address,
    required String description,
    required List<ListingPhoto> photos,
    required String amenities,
    required String houseRules,
    required List<ListingRoomInput> rooms,
  }) {
    final uid = requireUid();
    requireVerifiedEmail('list a property');
    final cleanName = _text(name, 'Property name', 100);
    _checkCommon(type, photos);
    final cleanArea = _text(area, 'Area', 100);
    final cleanCity = _text(city, 'City', 100);
    final cleanAddress = _text(address, 'Address', 220);
    final cleanDescription = _text(description, 'Description', 2000);
    final (references, uploads) = _resolvePhotos(photos);
    final amenityList = _amenityList(amenities);
    final ruleList = _ruleList(houseRules);
    if (rooms.isEmpty || rooms.length > 10) {
      throw const BookingServiceException('Add between 1 and 10 room types.');
    }
    // Rooms are saved cheapest first: the rules require rooms[0] to hold the
    // starting price. Ids follow the saved order.
    final sorted = [...rooms]
      ..sort((a, b) => a.pricePerNight.compareTo(b.pricePerNight));
    final roomMaps = [
      for (final (index, room) in sorted.indexed)
        _roomMap(room, 'room-${index + 1}'),
    ];

    final stayRef = _db.collection('stays').doc(listingId);
    final userRef = _db.collection('users').doc(uid);
    return guardWrite(
      () => _db.runTransaction((transaction) async {
        final existing = await transaction.get(stayRef);
        if (existing.exists) {
          if (existing.data()?['hostId'] == uid) return;
          throw const BookingServiceException(
            'This listing reference is unavailable.',
          );
        }
        final profile = (await transaction.get(userRef)).data();
        if (profile == null) {
          throw const BookingServiceException(
            'Complete your account profile first.',
          );
        }
        requireNoRecentAction(profile);

        _writePhotos(transaction, listingId, uid, uploads);
        transaction.set(stayRef, {
          'id': listingId,
          'hostId': uid,
          'name': cleanName,
          'type': type,
          'area': cleanArea,
          'city': cleanCity,
          'address': cleanAddress,
          'description': cleanDescription,
          'photos': references,
          'amenities': amenityList,
          'houseRules': ruleList,
          'rooms': roomMaps,
          'approval': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
          'startingPricePerNight': roomMaps.first['pricePerNight'],
          'cancellationPolicy': 'Free cancellation before your check-in date.',
          'rating': 0,
          'reviewCount': 0,
          'ratingSum': 0,
          'reviews': <Object>[],
        });
        transaction.update(userRef, {
          'isHost': true,
          'lastActionAt': FieldValue.serverTimestamp(),
        });
        writeNotification(
          transaction,
          _db,
          uid: uid,
          title: 'Listing submitted',
          message: '$cleanName is waiting for approval.',
          refType: 'stay',
          refId: listingId,
        );
      }),
    );
  }

  /// Saves a host's changes to a listing. Two writes, because the rules
  /// check text/photos and rooms separately: first everything except rooms,
  /// then the rooms (only when they changed).
  ///
  /// [rooms] is the final list: the first entries are the existing rooms in
  /// their current order, anything after them is a new room. Changing the
  /// name, type or address, or adding a room, sends the listing back for
  /// review.
  Future<void> updateListing({
    required String listingId,
    required String name,
    required String type,
    required String area,
    required String city,
    required String address,
    required String description,
    required List<ListingPhoto> photos,
    required String amenities,
    required String houseRules,
    required List<ListingRoomInput> rooms,
  }) async {
    final uid = requireUid();
    requireVerifiedEmail('edit a listing');
    final cleanName = _text(name, 'Property name', 100);
    _checkCommon(type, photos);
    final cleanArea = _text(area, 'Area', 100);
    final cleanCity = _text(city, 'City', 100);
    final cleanAddress = _text(address, 'Address', 220);
    final cleanDescription = _text(description, 'Description', 2000);
    final (references, uploads) = _resolvePhotos(photos);
    final amenityList = _amenityList(amenities);
    final ruleList = _ruleList(houseRules);
    if (rooms.isEmpty || rooms.length > 10) {
      throw const BookingServiceException('Add between 1 and 10 room types.');
    }
    for (final room in rooms) {
      if (room.pricePerNight < rooms.first.pricePerNight) {
        throw const BookingServiceException(
          'The first room type must be the cheapest. Its price sets the '
          '"from" price of the listing.',
        );
      }
    }

    final stayRef = _db.collection('stays').doc(listingId);
    final userRef = _db.collection('users').doc(uid);
    Map<String, dynamic>? before;

    await guardWrite(
      () => _db.runTransaction((transaction) async {
        final stay = (await transaction.get(stayRef)).data();
        final profile = (await transaction.get(userRef)).data();
        if (stay == null || stay['hostId'] != uid || profile == null) {
          throw const BookingServiceException('Listing not found.');
        }
        before = stay;
        final approval = stay['approval'];
        if (approval == 'archived') {
          throw const BookingServiceException(
            'An archived listing cannot be edited.',
          );
        }
        final oldRooms = (stay['rooms'] as List).length;
        if (rooms.length < oldRooms) {
          throw const BookingServiceException(
            'Room types cannot be removed once a listing is saved.',
          );
        }
        final oldReferences = (stay['photos'] as List).cast<String>();
        final needsReview =
            cleanName != stay['name'] ||
            type != stay['type'] ||
            cleanAddress != stay['address'];
        final changes = <String, Object?>{
          'name': cleanName,
          'type': type,
          'area': cleanArea,
          'city': cleanCity,
          'address': cleanAddress,
          'description': cleanDescription,
          'photos': references,
          'amenities': amenityList,
          'houseRules': ruleList,
          if (needsReview || approval == 'rejected') 'approval': 'pending',
        };
        final infoChanged = changes.entries.any(
          (entry) => !_sameValue(stay[entry.key], entry.value),
        );
        if (!infoChanged) return;
        requireNoRecentAction(profile);

        final stillUsed = references.toSet();
        _writePhotos(transaction, listingId, uid, uploads);
        for (final old in oldReferences) {
          if (old.startsWith('fs:') && !stillUsed.contains(old)) {
            transaction.delete(
              _db.collection('stay_photos').doc(old.substring(3)),
            );
          }
        }
        transaction.update(stayRef, changes);
        transaction.update(userRef, {
          'lastActionAt': FieldValue.serverTimestamp(),
        });
      }),
    );

    final snapshot = before;
    if (snapshot == null) return;
    final oldRoomMaps = (snapshot['rooms'] as List)
        .map((room) => Map<String, dynamic>.from(room as Map))
        .toList();
    final roomMaps = [
      for (final (index, room) in rooms.indexed)
        index < oldRoomMaps.length
            ? _editedRoom(room, oldRoomMaps[index])
            : _roomMap(room, _newRoomId(oldRoomMaps, index)),
    ];
    final roomsChanged = !_sameValue(snapshot['rooms'], roomMaps);
    if (!roomsChanged) return;
    await guardWrite(
      () => _db.runTransaction((transaction) async {
        final stay = (await transaction.get(stayRef)).data();
        if (stay == null || stay['hostId'] != uid) {
          throw const BookingServiceException('Listing not found.');
        }
        final added = roomMaps.length > (stay['rooms'] as List).length;
        transaction.update(stayRef, {
          'rooms': roomMaps,
          'startingPricePerNight': roomMaps.first['pricePerNight'],
          if (added || stay['approval'] == 'rejected') 'approval': 'pending',
        });
      }),
    );
  }

  /// Keeps an existing room's id and extra fields; only what the host may
  /// edit changes. Units can grow but not shrink (bookings depend on them).
  Map<String, Object?> _editedRoom(
    ListingRoomInput room,
    Map<String, dynamic> existing,
  ) {
    final beds = (existing['bedsAvailable'] as num).toInt();
    if (room.bedsAvailable < beds) {
      throw BookingServiceException(
        '${existing['name']}: the number of units can be raised but not '
        'lowered. To remove units, block their dates instead.',
      );
    }
    return _roomMap(room, existing['id'] as String, existing);
  }

  /// A room id that no existing room uses (ids are never reused).
  static String _newRoomId(List<Map<String, dynamic>> oldRooms, int index) {
    final used = oldRooms.map((room) => room['id']).toSet();
    var number = index + 1;
    while (used.contains('room-$number')) {
      number++;
    }
    return 'room-$number';
  }

  static bool _sameValue(Object? a, Object? b) {
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_sameValue(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key) || !_sameValue(a[key], b[key])) return false;
      }
      return true;
    }
    return a == b;
  }

  static String _photoLink(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        link.contains(RegExp(r'[\s@]'))) {
      throw const BookingServiceException(
        'Each photo must be a public HTTPS image link.',
      );
    }
    return uri.toString();
  }
}
