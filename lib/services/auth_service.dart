import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';

class AccountException implements Exception {
  final String message;
  const AccountException(this.message);

  @override
  String toString() => message;
}

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;

  AuthService._internal() {
    _auth.authStateChanges().first.then((user) async {
      try {
        if (user != null) await _openAccount(user);
      } catch (_) {
        await _auth.signOut();
        restoreError = 'Your session could not be restored. Sign in again.';
      } finally {
        isRestoring = false;
        notifyListeners();
      }
    });
  }

  final _auth = FirebaseAuth.instance;
  StreamSubscription<User?>? _tokenWatch;
  UserModel? _currentUser;
  String? restoreError;
  bool isRestoring = true;
  bool _isAdmin = false;

  UserModel? get currentUser => _currentUser;
  bool get isAdmin => _isAdmin;
  bool get isEmailVerified => _auth.currentUser?.emailVerified == true;

  Future<void> _openAccount(
    User user, {
    String? name,
    String? phone,
    bool requireAdmin = false,
  }) async {
    final token = await user.getIdTokenResult();
    final admin = token.claims?['admin'] == true && user.emailVerified;
    if (requireAdmin && !admin) {
      throw const AccountException(
        'This account has not been provisioned for admin access.',
      );
    }

    final email = user.email;
    if (email == null) {
      throw const AccountException(
        'This sign-in method does not have an email address.',
      );
    }
    final preferences = await SharedPreferences.getInstance();
    final profileKey = 'bookme.profile.${user.uid}';
    final savedProfile = preferences.getString(profileKey);
    final profile = savedProfile == null
        ? UserModel(
            id: user.uid,
            name: name ?? user.displayName ?? email.split('@').first,
            email: email,
            phone: phone ?? '',
            university: '',
            cnicNumber: '',
            avatarUrl: '',
            studentStatus: StudentVerificationStatus.none,
          )
        : UserModel.fromMap(
            jsonDecode(savedProfile) as Map<String, dynamic>,
          );
    if (savedProfile == null &&
        !await preferences.setString(
          profileKey,
          jsonEncode(profile.toMap()),
        )) {
      throw const AccountException('Your profile could not be saved.');
    }

    if (_auth.currentUser?.uid != user.uid) return;
    await _tokenWatch?.cancel();
    _currentUser = profile;
    _isAdmin = admin;
    restoreError = null;
    _tokenWatch = _auth.idTokenChanges().listen((activeUser) async {
      if (activeUser?.uid != user.uid) {
        await _closeAccount();
        return;
      }
      try {
        final refreshed = await activeUser!.getIdTokenResult();
        if (_auth.currentUser?.uid != user.uid) return;
        _isAdmin =
            refreshed.claims?['admin'] == true && activeUser.emailVerified;
      } on FirebaseAuthException {
        _isAdmin = false;
      }
      notifyListeners();
    }, onError: (Object _) {});
    notifyListeners();
  }

  Future<void> signIn(
    String email,
    String password, {
    bool requireAdmin = false,
  }) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      try {
        await _openAccount(result.user!, requireAdmin: requireAdmin);
      } catch (_) {
        await _auth.signOut();
        rethrow;
      }
    } on FirebaseAuthException catch (error) {
      throw AccountException(_authMessage(error));
    }
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      try {
        await _openAccount(result.user!, name: name, phone: phone);
      } catch (_) {
        await _auth.signOut();
        throw const AccountException(
          'Your account was created. Sign in to finish setting up your profile.',
        );
      }
    } on FirebaseAuthException catch (error) {
      throw AccountException(_authMessage(error));
    }
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    final user = _currentUser;
    if (user == null) throw const AccountException('Sign in again.');
    final updated = user.copyWith(name: name, phone: phone);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'bookme.profile.${user.id}',
      jsonEncode(updated.toMap()),
    );
    _currentUser = updated;
    notifyListeners();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') {
        throw AccountException(_authMessage(error));
      }
    }
  }

  Future<void> sendEmailVerification() async {
    final account = _auth.currentUser;
    if (account == null) throw const AccountException('Sign in again.');
    await account.sendEmailVerification();
  }

  Future<bool> refreshEmailVerification() async {
    final account = _auth.currentUser;
    if (account == null) throw const AccountException('Sign in again.');
    await account.reload();
    await _auth.currentUser?.getIdToken(true);
    notifyListeners();
    return isEmailVerified;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _closeAccount();
  }

  Future<void> _closeAccount() async {
    _currentUser = null;
    _isAdmin = false;
    unawaited(_tokenWatch?.cancel());
    _tokenWatch = null;
    notifyListeners();
  }

  String _authMessage(FirebaseAuthException error) => switch (error.code) {
    'invalid-email' => 'Enter a valid email address.',
    'email-already-in-use' => 'An account already uses this email.',
    'invalid-credential' ||
    'user-not-found' ||
    'wrong-password' => 'Email or password is incorrect.',
    'weak-password' => 'Choose a stronger password.',
    'user-disabled' => 'This account is disabled.',
    'too-many-requests' => 'Too many attempts. Try again in a few minutes.',
    _ => 'Authentication failed. Please try again.',
  };
}
