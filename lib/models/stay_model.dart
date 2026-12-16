class CampusDistance {
  final String campusName;
  final String distanceKm;
  final int travelTimeMins;

  CampusDistance({
    required this.campusName,
    required this.distanceKm,
    required this.travelTimeMins,
  });

  factory CampusDistance.fromMap(Map<String, dynamic> map) {
    return CampusDistance(
      campusName: map['campusName']?.toString() ?? '',
      distanceKm: map['distanceKm']?.toString() ?? '',
      travelTimeMins: (map['travelTimeMins'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'campusName': campusName,
      'distanceKm': distanceKm,
      'travelTimeMins': travelTimeMins,
    };
  }
}

class RoomOption {
  final String id;
  final String name; // e.g. "Shared Dorm Bed (4-Bed)", "Private Room with Bath"
  final double pricePerNight;
  final int bedsAvailable;
  final int guestCapacity;
  final String capacityInfo;
  final List<String> features;

  RoomOption({
    required this.id,
    required this.name,
    required this.pricePerNight,
    required this.bedsAvailable,
    required this.capacityInfo,
    required this.features,
    this.guestCapacity = 1,
  });

  factory RoomOption.fromMap(Map<String, dynamic> map) {
    return RoomOption(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      pricePerNight: (map['pricePerNight'] as num?)?.toDouble() ?? 0,
      bedsAvailable: (map['bedsAvailable'] as num?)?.toInt() ?? 0,
      guestCapacity: (map['guestCapacity'] as num?)?.toInt() ?? 1,
      capacityInfo: map['capacityInfo']?.toString() ?? '',
      features:
          (map['features'] as List?)
              ?.map((feature) => feature.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'pricePerNight': pricePerNight,
      'bedsAvailable': bedsAvailable,
      'guestCapacity': guestCapacity,
      'capacityInfo': capacityInfo,
      'features': features,
    };
  }
}

class StayReview {
  final String id;
  final String userName;
  final String userAvatar;
  final double rating;
  final String date;
  final String comment;
  final double cleanlinessRating;
  final double foodRating;
  final double staffRating;
  final bool hidden;

  StayReview({
    required this.id,
    required this.userName,
    required this.userAvatar,
    required this.rating,
    required this.date,
    required this.comment,
    required this.cleanlinessRating,
    required this.foodRating,
    required this.staffRating,
    this.hidden = false,
  });

  factory StayReview.fromMap(Map<String, dynamic> map) {
    return StayReview(
      id: map['id']?.toString() ?? '',
      userName: map['userName']?.toString() ?? '',
      userAvatar: map['userAvatar']?.toString() ?? '',
      rating: (map['rating'] as num?)?.toDouble() ?? 0,
      date: map['date']?.toString() ?? '',
      comment: map['comment']?.toString() ?? '',
      cleanlinessRating: (map['cleanlinessRating'] as num?)?.toDouble() ?? 0,
      foodRating: (map['foodRating'] as num?)?.toDouble() ?? 0,
      staffRating: (map['staffRating'] as num?)?.toDouble() ?? 0,
      hidden: map['hidden'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userName': userName,
      'userAvatar': userAvatar,
      'rating': rating,
      'date': date,
      'comment': comment,
      'cleanlinessRating': cleanlinessRating,
      'foodRating': foodRating,
      'staffRating': staffRating,
      'hidden': hidden,
    };
  }
}

class StayModel {
  final String id;
  final String name;
  final String type; // Hostel, Hotel, Guest House
  final String area; // e.g. F-7, G-11, Blue Area, H-12
  final String city; // Islamabad, Rawalpindi
  final String address;
  final double rating;
  final int reviewCount;
  final int safetyScore; // 0 - 100
  final double foodRating; // 0.0 - 5.0
  final double startingPricePerNight;
  final List<String> photos;
  final String description;
  final List<CampusDistance> nearbyCampuses;
  final List<String>
  amenities; // Wi-Fi, Study Desk, Meals, Generator, Security Guard, Laundry
  final List<String> houseRules; // Quiet hours, Visitor policy, Smoking policy
  final String cancellationPolicy; // Flexible, Moderate, Strict
  final List<RoomOption> rooms;
  final List<StayReview> reviews;
  final bool isStudentPick;
  final bool isPopular;
  final String hostId;
  final String approval;

  StayModel({
    required this.id,
    required this.name,
    required this.type,
    required this.area,
    required this.city,
    required this.address,
    required this.rating,
    required this.reviewCount,
    required this.safetyScore,
    required this.foodRating,
    required this.startingPricePerNight,
    required this.photos,
    required this.description,
    required this.nearbyCampuses,
    required this.amenities,
    required this.houseRules,
    required this.cancellationPolicy,
    required this.rooms,
    required this.reviews,
    this.isStudentPick = false,
    this.isPopular = false,
    this.hostId = '',
    this.approval = '',
  });

  StayModel withHostId(String hostId) {
    return StayModel(
      id: id,
      name: name,
      type: type,
      area: area,
      city: city,
      address: address,
      rating: rating,
      reviewCount: reviewCount,
      safetyScore: safetyScore,
      foodRating: foodRating,
      startingPricePerNight: startingPricePerNight,
      photos: photos,
      description: description,
      nearbyCampuses: nearbyCampuses,
      amenities: amenities,
      houseRules: houseRules,
      cancellationPolicy: cancellationPolicy,
      rooms: rooms,
      reviews: reviews,
      isStudentPick: isStudentPick,
      isPopular: isPopular,
      hostId: hostId,
      approval: approval,
    );
  }

  factory StayModel.fromMap(Map<String, dynamic> map) {
    return StayModel(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      type: map['type']?.toString() ?? 'Hostel',
      area: map['area']?.toString() ?? '',
      city: map['city']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      rating: (map['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (map['reviewCount'] as num?)?.toInt() ?? 0,
      safetyScore: (map['safetyScore'] as num?)?.toInt() ?? 0,
      foodRating: (map['foodRating'] as num?)?.toDouble() ?? 0,
      startingPricePerNight:
          (map['startingPricePerNight'] as num?)?.toDouble() ?? 0,
      photos:
          (map['photos'] as List?)?.map((photo) => photo.toString()).toList() ??
          const [],
      description: map['description']?.toString() ?? '',
      nearbyCampuses:
          (map['nearbyCampuses'] as List?)
              ?.whereType<Map>()
              .map(
                (campus) =>
                    CampusDistance.fromMap(Map<String, dynamic>.from(campus)),
              )
              .toList() ??
          const [],
      amenities:
          (map['amenities'] as List?)
              ?.map((amenity) => amenity.toString())
              .toList() ??
          const [],
      houseRules:
          (map['houseRules'] as List?)
              ?.map((rule) => rule.toString())
              .toList() ??
          const [],
      cancellationPolicy: map['cancellationPolicy']?.toString() ?? 'Flexible',
      rooms:
          (map['rooms'] as List?)
              ?.whereType<Map>()
              .map(
                (room) => RoomOption.fromMap(Map<String, dynamic>.from(room)),
              )
              .toList() ??
          const [],
      reviews:
          (map['reviews'] as List?)
              ?.whereType<Map>()
              .map(
                (review) =>
                    StayReview.fromMap(Map<String, dynamic>.from(review)),
              )
              .toList() ??
          const [],
      isStudentPick: map['isStudentPick'] == true,
      isPopular: map['isPopular'] == true,
      hostId: map['hostId']?.toString() ?? '',
      approval: map['approval']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'area': area,
      'city': city,
      'address': address,
      'rating': rating,
      'reviewCount': reviewCount,
      'safetyScore': safetyScore,
      'foodRating': foodRating,
      'startingPricePerNight': startingPricePerNight,
      'photos': photos,
      'description': description,
      'nearbyCampuses': nearbyCampuses.map((campus) => campus.toMap()).toList(),
      'amenities': amenities,
      'houseRules': houseRules,
      'cancellationPolicy': cancellationPolicy,
      'rooms': rooms.map((room) => room.toMap()).toList(),
      'reviews': reviews.map((review) => review.toMap()).toList(),
      'isStudentPick': isStudentPick,
      'isPopular': isPopular,
      'hostId': hostId,
      'approval': approval,
    };
  }
}
