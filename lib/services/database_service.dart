import 'package:flutter/foundation.dart';
import '../models/stay_model.dart';
import '../models/booking_model.dart';
import '../data/dummy_data.dart';

class DatabaseService extends ChangeNotifier {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  final List<StayModel> _liveStays = List.from(DummyData.stays);
  final List<BookingModel> _liveBookings = List.from(DummyData.bookings);

  List<StayModel> get liveStays => List.unmodifiable(_liveStays);
  List<BookingModel> get liveBookings => List.unmodifiable(_liveBookings);

  Future<List<StayModel>> fetchStays({
    String? query,
    String? category,
    double? maxPrice,
    String? city,
  }) async {
    await Future.delayed(const Duration(milliseconds: 250));

    return _liveStays.where((stay) {
      bool matchesQuery = query == null ||
          query.isEmpty ||
          stay.name.toLowerCase().contains(query.toLowerCase()) ||
          stay.area.toLowerCase().contains(query.toLowerCase()) ||
          stay.city.toLowerCase().contains(query.toLowerCase());

      bool matchesCategory = category == null || category == 'All' || stay.type == category;
      bool matchesPrice = maxPrice == null || stay.startingPricePerNight <= maxPrice;
      bool matchesCity = city == null || stay.city.toLowerCase() == city.toLowerCase();

      return matchesQuery && matchesCategory && matchesPrice && matchesCity;
    }).toList();
  }

  Future<bool> addListing(StayModel stay) async {
    await Future.delayed(const Duration(milliseconds: 500));
    _liveStays.insert(0, stay);
    DummyData.stays.insert(0, stay);
    notifyListeners();
    return true;
  }

  Future<bool> createBooking(BookingModel booking) async {
    await Future.delayed(const Duration(milliseconds: 500));
    _liveBookings.insert(0, booking);
    DummyData.bookings.insert(0, booking);
    notifyListeners();
    return true;
  }

  Future<List<BookingModel>> fetchUserBookings(String userId) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_liveBookings);
  }

  Future<bool> submitStudentVerification({
    required String userId,
    required String university,
    required String idNumber,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    return true;
  }
}
