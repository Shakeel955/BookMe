import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../data/dummy_data.dart';
import 'api_service.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    init();
  }

  UserModel? _currentUser = DummyData.currentUser;
  bool _isLoggedIn = true;
  bool _initialized = false;
  String? _sessionToken;

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _isLoggedIn;
  bool get isInitialized => _initialized;
  String? get sessionToken => _sessionToken;

  Future<void> init() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJsonStr = prefs.getString('saved_user_profile');
      final isLoggedInPref = prefs.getBool('is_logged_in');
      final token = prefs.getString('session_token');

      if (token != null) {
        _sessionToken = token;
        ApiService().setAuthToken(token);
      }

      if (userJsonStr != null && userJsonStr.isNotEmpty) {
        final Map<String, dynamic> map = jsonDecode(userJsonStr);
        _currentUser = UserModel(
          id: map['id'] ?? 'u1',
          name: map['name'] ?? 'Ali Raza',
          email: map['email'] ?? 'ali.raza@student.nust.edu.pk',
          phone: map['phone'] ?? '+92 300 1234567',
          university: map['university'] ?? 'NUST Islamabad',
          cnicNumber: map['cnicNumber'] ?? '61101-1234567-1',
          avatarUrl: map['avatarUrl'] ?? 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400',
          studentStatus: StudentVerificationStatus.values[map['studentStatus'] ?? 2],
          isHost: map['isHost'] ?? false,
        );
        DummyData.currentUser = _currentUser!;
      }

      if (isLoggedInPref != null) {
        _isLoggedIn = isLoggedInPref;
      }
    } catch (e) {
      if (kDebugMode) print('AuthService init error: $e');
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_currentUser != null) {
        final map = {
          'id': _currentUser!.id,
          'name': _currentUser!.name,
          'email': _currentUser!.email,
          'phone': _currentUser!.phone,
          'university': _currentUser!.university,
          'cnicNumber': _currentUser!.cnicNumber,
          'avatarUrl': _currentUser!.avatarUrl,
          'studentStatus': _currentUser!.studentStatus.index,
          'isHost': _currentUser!.isHost,
        };
        await prefs.setString('saved_user_profile', jsonEncode(map));
      } else {
        await prefs.remove('saved_user_profile');
      }
      await prefs.setBool('is_logged_in', _isLoggedIn);
      if (_sessionToken != null) {
        await prefs.setString('session_token', _sessionToken!);
      } else {
        await prefs.remove('session_token');
      }
    } catch (e) {
      if (kDebugMode) print('AuthService save error: $e');
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    final response = await ApiService().post('/auth/login', {'email': email, 'password': password});
    final isStudent = email.toLowerCase().contains('.edu.pk');

    String userId = 'u_${DateTime.now().millisecondsSinceEpoch}';
    String token = 'token_${DateTime.now().millisecondsSinceEpoch}';

    if (response.success && response.data is Map) {
      userId = response.data['user']?['id'] ?? userId;
      token = response.data['token'] ?? token;
    }

    _sessionToken = token;
    ApiService().setAuthToken(token);

    _currentUser = UserModel(
      id: userId,
      name: email.split('@').first.replaceAll('.', ' ').toUpperCase(),
      email: email,
      phone: '+92 300 1234567',
      university: isStudent ? 'NUST Islamabad' : 'Islamabad Higher Education',
      cnicNumber: '61101-1234567-1',
      avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400',
      studentStatus: isStudent ? StudentVerificationStatus.verified : StudentVerificationStatus.none,
      isHost: false,
    );
    _isLoggedIn = true;
    DummyData.currentUser = _currentUser!;
    await _saveToPrefs();
    notifyListeners();
    return true;
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final response = await ApiService().post('/auth/register', {
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
    });

    final isStudent = email.toLowerCase().contains('.edu.pk');
    String userId = 'u_${DateTime.now().millisecondsSinceEpoch}';
    String token = 'token_${DateTime.now().millisecondsSinceEpoch}';

    if (response.success && response.data is Map) {
      userId = response.data['user']?['id'] ?? userId;
      token = response.data['token'] ?? token;
    }

    _sessionToken = token;
    ApiService().setAuthToken(token);

    _currentUser = UserModel(
      id: userId,
      name: name,
      email: email,
      phone: phone,
      university: isStudent ? 'NUST Islamabad' : 'Islamabad Student Residence',
      cnicNumber: '61101-1234567-1',
      avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400',
      studentStatus: isStudent ? StudentVerificationStatus.verified : StudentVerificationStatus.pending,
      isHost: false,
    );
    _isLoggedIn = true;
    DummyData.currentUser = _currentUser!;
    await _saveToPrefs();
    notifyListeners();
    return true;
  }

  Future<void> updateProfile(UserModel updatedUser) async {
    _currentUser = updatedUser;
    DummyData.currentUser = updatedUser;
    await _saveToPrefs();
    notifyListeners();
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    await ApiService().post('/auth/forgot-password', {'email': email});
    return true;
  }

  Future<bool> verifyPhoneOtp(String code) async {
    await ApiService().post('/auth/verify-otp', {'code': code});
    return code == '4821' || code.length == 4;
  }

  Future<void> signOut() async {
    await ApiService().post('/auth/logout', {});
    _isLoggedIn = false;
    _sessionToken = null;
    ApiService().setAuthToken(null);
    await _saveToPrefs();
    notifyListeners();
  }
}
