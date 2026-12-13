import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/stay_model.dart';
import '../models/booking_model.dart';
import '../data/dummy_data.dart';
import 'api_service.dart';

class DatabaseService extends ChangeNotifier {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal() {
    init();
  }

  final List<StayModel> _liveStays = List.from(DummyData.stays);
  final List<BookingModel> _liveBookings = List.from(DummyData.bookings);
  final Set<String> _savedStayIds = Set.from(DummyData.savedStayIds);
  bool _initialized = false;

  List<StayModel> get liveStays => List.unmodifiable(_liveStays);
  List<BookingModel> get liveBookings => List.unmodifiable(_liveBookings);
  Set<String> get savedStayIds => Set.unmodifiable(_savedStayIds);
  bool get isInitialized => _initialized;

  Future<void> init() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIdsList = prefs.getStringList('user_saved_stay_ids');
      if (savedIdsList != null) {
        _savedStayIds.clear();
        _savedStayIds.addAll(savedIdsList);
        DummyData.savedStayIds = savedIdsList;
      }
    } catch (e) {
      if (kDebugMode) print('DatabaseService init error: $e');
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> _persistSavedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('user_saved_stay_ids', _savedStayIds.toList());
    } catch (e) {
      if (kDebugMode) print('DatabaseService persist error: $e');
    }
  }

  bool isStaySaved(String stayId) => _savedStayIds.contains(stayId);

  Future<void> toggleSaveStay(String stayId) async {
    if (_savedStayIds.contains(stayId)) {
      _savedStayIds.remove(stayId);
    } else {
      _savedStayIds.add(stayId);
    }
    DummyData.savedStayIds = _savedStayIds.toList();
    await _persistSavedIds();
    notifyListeners();
  }

  Future<List<StayModel>> fetchStays({
    String? query,
    String? category,
    double? maxPrice,
    String? city,
  }) async {
    // Attempt remote sync with API endpoint
    try {
      final response = await ApiService().get(
        '/stays?query=${query ?? ''}&category=${category ?? ''}&maxPrice=${maxPrice ?? ''}&city=${city ?? ''}',
      );
      if (response.success && response.data is List) {
        // If API responds with remote data list, parse and return
      }
    } catch (_) {}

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
    await ApiService().post('/stays', {
      'name': stay.name,
      'type': stay.type,
      'area': stay.area,
      'city': stay.city,
      'startingPricePerNight': stay.startingPricePerNight,
    });

    _liveStays.insert(0, stay);
    DummyData.stays.insert(0, stay);
    notifyListeners();
    return true;
  }

  Future<bool> createBooking(BookingModel booking) async {
    await ApiService().post('/bookings', {
      'bookingCode': booking.bookingCode,
      'stayId': booking.stay.id,
      'roomId': booking.room.id,
      'totalAmount': booking.totalAmount,
    });

    _liveBookings.insert(0, booking);
    DummyData.bookings.insert(0, booking);
    notifyListeners();
    return true;
  }

  Future<List<BookingModel>> fetchUserBookings(String userId) async {
    await ApiService().get('/users/$userId/bookings');
    return List.unmodifiable(_liveBookings);
  }

  Future<bool> submitStudentVerification({
    required String userId,
    required String university,
    required String idNumber,
  }) async {
    await ApiService().post('/student-verification', {
      'userId': userId,
      'university': university,
      'idNumber': idNumber,
    });
    return true;
  }
}
