import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dummy_data.dart';
import '../firebase_options.dart';
import '../models/booking_model.dart';
import '../models/stay_model.dart';
import 'auth_service.dart';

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
  String? _lastError;

  List<StayModel> get liveStays => List.unmodifiable(_liveStays);
  List<BookingModel> get liveBookings => List.unmodifiable(_liveBookings);
  Set<String> get savedStayIds => Set.unmodifiable(_savedStayIds);
  bool get isInitialized => _initialized;
  bool get isDemoMode => !FirebaseBootstrap.isInitialized;
  String? get lastError => _lastError;

  Future<void> init() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIds = prefs.getStringList('user_saved_stay_ids');
      if (savedIds != null) {
        _savedStayIds
          ..clear()
          ..addAll(savedIds);
        DummyData.savedStayIds = savedIds;
      }

      if (FirebaseBootstrap.isInitialized) {
        final userId = AuthService().currentUser?.id;
        if (userId != null && userId.isNotEmpty) {
          final profile = await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();
          final remoteIds = profile.data()?['savedStayIds'] as List?;
          if (remoteIds != null) {
            _savedStayIds
              ..clear()
              ..addAll(remoteIds.map((id) => id.toString()));
          }
        }
      }
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Unable to load saved stays.';
    } catch (error) {
      _lastError = 'Unable to load local saved stays.';
      if (kDebugMode) debugPrint('DatabaseService init error: $error');
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> _persistSavedIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('user_saved_stay_ids', _savedStayIds.toList());

    if (FirebaseBootstrap.isInitialized) {
      final userId = AuthService().currentUser?.id;
      if (userId != null && userId.isNotEmpty) {
        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'savedStayIds': _savedStayIds.toList(),
        }, SetOptions(merge: true));
      }
    }
  }

  bool isStaySaved(String stayId) => _savedStayIds.contains(stayId);

  Future<void> toggleSaveStay(String stayId) async {
    _lastError = null;
    if (_savedStayIds.contains(stayId)) {
      _savedStayIds.remove(stayId);
    } else {
      _savedStayIds.add(stayId);
    }
    DummyData.savedStayIds = _savedStayIds.toList();

    try {
      await _persistSavedIds();
      notifyListeners();
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Unable to save this stay.';
      notifyListeners();
    } catch (error) {
      _lastError = 'Unable to save this stay.';
      notifyListeners();
    }
  }

  Future<List<StayModel>> fetchStays({
    String? query,
    String? category,
    double? maxPrice,
    String? city,
  }) async {
    _lastError = null;
    if (FirebaseBootstrap.isInitialized) {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('stays')
            .get();
        final stays = snapshot.docs
            .map((doc) => StayModel.fromMap(doc.data()))
            .toList();
        return _filterStays(
          stays,
          query: query,
          category: category,
          maxPrice: maxPrice,
          city: city,
        );
      } on FirebaseException catch (error) {
        _lastError = error.message ?? 'Unable to load stays.';
        notifyListeners();
        return [];
      }
    }

    return _filterStays(
      _liveStays,
      query: query,
      category: category,
      maxPrice: maxPrice,
      city: city,
    );
  }

  Future<bool> addListing(StayModel stay) async {
    _lastError = null;
    try {
      final listing = stay.withHostId(AuthService().currentUser?.id ?? '');
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseFirestore.instance
            .collection('stays')
            .doc(listing.id)
            .set(listing.toMap());
      }
      _liveStays.insert(0, listing);
      DummyData.stays.insert(0, listing);
      notifyListeners();
      return true;
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Unable to add this listing.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> createBooking(BookingModel booking) async {
    _lastError = null;
    try {
      final userId = AuthService().currentUser?.id ?? booking.userId;
      final bookingWithUser = booking.copyWith(userId: userId);
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseFirestore.instance
            .collection('bookings')
            .doc(bookingWithUser.bookingCode)
            .set(bookingWithUser.toMap());
      }
      _liveBookings.insert(0, bookingWithUser);
      DummyData.bookings.insert(0, bookingWithUser);
      notifyListeners();
      return true;
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Unable to create this booking.';
      notifyListeners();
      return false;
    }
  }

  Future<List<BookingModel>> fetchUserBookings(String userId) async {
    _lastError = null;
    if (!FirebaseBootstrap.isInitialized) {
      return List.unmodifiable(_liveBookings);
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .get();
      return snapshot.docs
          .map((doc) => BookingModel.fromMap(doc.data()))
          .toList();
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Unable to load bookings.';
      notifyListeners();
      return [];
    }
  }

  Future<bool> submitStudentVerification({
    required String userId,
    required String university,
    required String idNumber,
  }) async {
    _lastError = null;
    try {
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseFirestore.instance
            .collection('student_verifications')
            .doc(userId)
            .set({
              'userId': userId,
              'university': university,
              'idNumber': idNumber,
              'status': 'pending',
              'submittedAt': FieldValue.serverTimestamp(),
            });
      }
      return true;
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Unable to submit student verification.';
      notifyListeners();
      return false;
    }
  }

  List<StayModel> _filterStays(
    List<StayModel> stays, {
    String? query,
    String? category,
    double? maxPrice,
    String? city,
  }) {
    return stays.where((stay) {
      final normalizedQuery = query?.toLowerCase() ?? '';
      final matchesQuery =
          normalizedQuery.isEmpty ||
          stay.name.toLowerCase().contains(normalizedQuery) ||
          stay.area.toLowerCase().contains(normalizedQuery) ||
          stay.city.toLowerCase().contains(normalizedQuery);
      final matchesCategory =
          category == null || category == 'All' || stay.type == category;
      final matchesPrice =
          maxPrice == null || stay.startingPricePerNight <= maxPrice;
      final matchesCity =
          city == null ||
          city.isEmpty ||
          stay.city.toLowerCase() == city.toLowerCase();
      return matchesQuery && matchesCategory && matchesPrice && matchesCity;
    }).toList();
  }
}
