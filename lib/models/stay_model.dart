class CampusDistance {
  final String campusName;
  final String distanceKm;
  final int travelTimeMins;

  CampusDistance({
    required this.campusName,
    required this.distanceKm,
    required this.travelTimeMins,
  });
}

class RoomOption {
  final String id;
  final String name; // e.g. "Shared Dorm Bed (4-Bed)", "Private Room with Bath"
  final double pricePerNight;
  final int bedsAvailable;
  final String capacityInfo;
  final List<String> features;

  RoomOption({
    required this.id,
    required this.name,
    required this.pricePerNight,
    required this.bedsAvailable,
    required this.capacityInfo,
    required this.features,
  });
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
  });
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
  final List<String> amenities; // Wi-Fi, Study Desk, Meals, Generator, Security Guard, Laundry
  final List<String> houseRules; // Quiet hours, Visitor policy, Smoking policy
  final String cancellationPolicy; // Flexible, Moderate, Strict
  final List<RoomOption> rooms;
  final List<StayReview> reviews;
  final bool isStudentPick;
  final bool isPopular;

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
  });
}
