import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dummy_data.dart';
import '../firebase_options.dart';
import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    init();
  }

  UserModel? _currentUser;
  bool _isLoggedIn = false;
  bool _initialized = false;
  String? _sessionToken;
  String? _lastError;

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _isLoggedIn;
  bool get isInitialized => _initialized;
  bool get isDemoMode => !FirebaseBootstrap.isInitialized;
  String? get sessionToken => _sessionToken;
  String? get lastError => _lastError;

  Future<void> init() async {
    if (_initialized) return;

    try {
      if (FirebaseBootstrap.isInitialized) {
        final firebaseUser = FirebaseAuth.instance.currentUser;
        if (firebaseUser != null) {
          await _loadFirebaseUser(firebaseUser);
        } else {
          _isLoggedIn = false;
          _currentUser = null;
        }
      } else {
        await _loadDemoSession();
      }
    } on FirebaseAuthException catch (error) {
      _lastError = _firebaseAuthMessage(error);
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Firebase connection failed.';
    } catch (error) {
      _lastError = 'Unable to restore your session.';
      if (kDebugMode) debugPrint('AuthService init error: $error');
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> _loadDemoSession() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString('saved_user_profile');
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
    final token = prefs.getString('session_token');

    if (userJson != null && userJson.isNotEmpty) {
      _currentUser = UserModel.fromMap(
        jsonDecode(userJson) as Map<String, dynamic>,
      );
      DummyData.currentUser = _currentUser!;
    }
    _isLoggedIn = isLoggedIn && _currentUser != null;
    _sessionToken = token;
  }

  Future<void> _loadFirebaseUser(User firebaseUser) async {
    final profileRef = FirebaseFirestore.instance
        .collection('users')
        .doc(firebaseUser.uid);
    final profileSnapshot = await profileRef.get();

    if (profileSnapshot.exists) {
      _currentUser = UserModel.fromMap(profileSnapshot.data()!);
    } else {
      _currentUser = UserModel(
        id: firebaseUser.uid,
        name:
            firebaseUser.displayName ??
            (firebaseUser.email?.split('@').first ?? 'BookMe User'),
        email: firebaseUser.email ?? '',
        phone: firebaseUser.phoneNumber ?? '',
        university: '',
        cnicNumber: '',
        avatarUrl: firebaseUser.photoURL ?? '',
        studentStatus: StudentVerificationStatus.none,
      );
      await profileRef.set(_currentUser!.toMap());
    }

    _isLoggedIn = true;
    _sessionToken = await firebaseUser.getIdToken();
    DummyData.currentUser = _currentUser!;
  }

  Future<void> _saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (_currentUser != null) {
      await prefs.setString(
        'saved_user_profile',
        jsonEncode(_currentUser!.toMap()),
      );
    } else {
      await prefs.remove('saved_user_profile');
    }
    await prefs.setBool('is_logged_in', _isLoggedIn);
    if (_sessionToken != null) {
      await prefs.setString('session_token', _sessionToken!);
    } else {
      await prefs.remove('session_token');
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    _lastError = null;
    if (!email.contains('@')) {
      _lastError = 'Enter a valid email address.';
      notifyListeners();
      return false;
    }
    if (password.length < 8) {
      _lastError = 'Password must be at least 8 characters.';
      notifyListeners();
      return false;
    }

    try {
      if (FirebaseBootstrap.isInitialized) {
        final credential = await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
        await _loadFirebaseUser(credential.user!);
        await _saveToPrefs();
      } else {
        _currentUser = _demoUser(
          id: 'demo-${email.hashCode.abs()}',
          name: email.split('@').first.replaceAll('.', ' '),
          email: email,
          phone: '+92 300 1234567',
          studentStatus: email.toLowerCase().contains('.edu.pk')
              ? StudentVerificationStatus.verified
              : StudentVerificationStatus.none,
        );
        _isLoggedIn = true;
        _sessionToken = 'demo-session';
        DummyData.currentUser = _currentUser!;
        await _saveToPrefs();
      }

      notifyListeners();
      return true;
    } on FirebaseAuthException catch (error) {
      _lastError = _firebaseAuthMessage(error);
      notifyListeners();
      return false;
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Firebase connection failed.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    _lastError = null;
    if (name.trim().isEmpty || !email.contains('@') || password.length < 8) {
      _lastError =
          'Enter your name, a valid email, and a password with 8+ characters.';
      notifyListeners();
      return false;
    }

    try {
      if (FirebaseBootstrap.isInitialized) {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        await credential.user!.updateDisplayName(name);
        _currentUser = UserModel(
          id: credential.user!.uid,
          name: name,
          email: email,
          phone: phone,
          university: '',
          cnicNumber: '',
          avatarUrl: credential.user!.photoURL ?? '',
          studentStatus: StudentVerificationStatus.pending,
        );
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUser!.id)
            .set(_currentUser!.toMap());
        _isLoggedIn = true;
        _sessionToken = await credential.user!.getIdToken();
        DummyData.currentUser = _currentUser!;
        await _saveToPrefs();
      } else {
        _currentUser = _demoUser(
          id: 'demo-${email.hashCode.abs()}',
          name: name,
          email: email,
          phone: phone,
          studentStatus: email.toLowerCase().contains('.edu.pk')
              ? StudentVerificationStatus.pending
              : StudentVerificationStatus.none,
        );
        _isLoggedIn = true;
        _sessionToken = 'demo-session';
        DummyData.currentUser = _currentUser!;
        await _saveToPrefs();
      }

      notifyListeners();
      return true;
    } on FirebaseAuthException catch (error) {
      _lastError = _firebaseAuthMessage(error);
      notifyListeners();
      return false;
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Firebase connection failed.';
      notifyListeners();
      return false;
    }
  }

  Future<void> updateProfile(UserModel updatedUser) async {
    _lastError = null;
    try {
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(updatedUser.id)
            .set(updatedUser.toMap(), SetOptions(merge: true));
      }
      _currentUser = updatedUser;
      DummyData.currentUser = updatedUser;
      await _saveToPrefs();
      notifyListeners();
    } on FirebaseException catch (error) {
      _lastError = error.message ?? 'Profile update failed.';
      notifyListeners();
    }
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    _lastError = null;
    try {
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      }
      return true;
    } on FirebaseAuthException catch (error) {
      _lastError = _firebaseAuthMessage(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> verifyPhoneOtp(String code) async {
    if (FirebaseBootstrap.isInitialized) {
      _lastError =
          'Phone verification requires a configured SMS verification flow.';
      notifyListeners();
      return false;
    }
    return code == '4821';
  }

  Future<void> signOut() async {
    _lastError = null;
    try {
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseAuth.instance.signOut();
      }
      _isLoggedIn = false;
      _currentUser = null;
      _sessionToken = null;
      await _saveToPrefs();
      notifyListeners();
    } on FirebaseAuthException catch (error) {
      _lastError = _firebaseAuthMessage(error);
      notifyListeners();
    }
  }

  UserModel _demoUser({
    required String id,
    required String name,
    required String email,
    required String phone,
    required StudentVerificationStatus studentStatus,
  }) {
    return UserModel(
      id: id,
      name: name,
      email: email,
      phone: phone,
      university: email.toLowerCase().contains('.edu.pk')
          ? 'NUST Islamabad'
          : 'Islamabad Higher Education',
      cnicNumber: '',
      avatarUrl: '',
      studentStatus: studentStatus,
    );
  }

  String _firebaseAuthMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'email-already-in-use':
        return 'An account already uses this email.';
      case 'weak-password':
        return 'Use a stronger password with at least 8 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }
}
