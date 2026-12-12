import 'package:flutter/foundation.dart';
import '../models/user_model.dart';
import '../data/dummy_data.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  UserModel? _currentUser = DummyData.currentUser;
  bool _isLoggedIn = true;

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _isLoggedIn;

  Future<bool> signIn({required String email, required String password}) async {
    await Future.delayed(const Duration(milliseconds: 600));
    _currentUser = UserModel(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      name: email.split('@').first.replaceAll('.', ' ').toUpperCase(),
      email: email,
      phone: '+92 300 1234567',
      university: email.contains('.edu.pk') ? 'NUST Islamabad' : 'Islamabad Student',
      cnicNumber: '61101-1234567-1',
      avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400',
      studentStatus: email.contains('.edu.pk') ? StudentVerificationStatus.verified : StudentVerificationStatus.none,
      isHost: false,
    );
    _isLoggedIn = true;
    DummyData.currentUser = _currentUser!;
    notifyListeners();
    return true;
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    _currentUser = UserModel(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      email: email,
      phone: phone,
      university: 'NUST Islamabad',
      cnicNumber: '61101-1234567-1',
      avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400',
      studentStatus: StudentVerificationStatus.pending,
      isHost: false,
    );
    _isLoggedIn = true;
    DummyData.currentUser = _currentUser!;
    notifyListeners();
    return true;
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    await Future.delayed(const Duration(milliseconds: 400));
    return true;
  }

  Future<bool> verifyPhoneOtp(String code) async {
    await Future.delayed(const Duration(milliseconds: 400));
    return code == '4821' || code.length == 4;
  }

  Future<void> signOut() async {
    await Future.delayed(const Duration(milliseconds: 200));
    _isLoggedIn = false;
    notifyListeners();
  }
}
