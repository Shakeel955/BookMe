import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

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
        await _closeAccount();
        restoreError = 'Your session could not be restored. Sign in again.';
      } finally {
        isRestoring = false;
        notifyListeners();
      }
    });
  }

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileWatch;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _adminWatch;
  UserModel? _currentUser;
  String? restoreError;
  bool isRestoring = true;
  bool _isAdmin = false;

  UserModel? get currentUser => _currentUser;
  bool get isAdmin => _isAdmin;
  bool get isEmailVerified => _auth.currentUser?.emailVerified == true;

  DocumentReference<Map<String, dynamic>> _profileRef(String uid) =>
      _db.collection('users').doc(uid);

  /// Loads users/{uid}, creating a rules-compliant profile when it is missing
  /// (accounts created by earlier versions), then keeps it live.
  Future<void> _openAccount(
    User user, {
    String? name,
    String? phone,
    bool requireAdmin = false,
  }) async {
    final email = user.email;
    if (email == null) {
      throw const AccountException(
        'This sign-in method does not have an email address.',
      );
    }

    final adminDoc = await _db.collection('admins').doc(user.uid).get();
    final admin = adminDoc.exists;
    if (requireAdmin && !admin) {
      throw const AccountException(
        'This account has not been provisioned for admin access.',
      );
    }

    final ref = _profileRef(user.uid);
    var snapshot = await ref.get();
    if (!snapshot.exists) {
      final profile = UserModel(
        id: user.uid,
        name: (name ?? user.displayName ?? email.split('@').first).trim(),
        email: email,
        phone: phone ?? '',
        university: '',
        cnicNumber: '',
        avatarUrl: '',
        studentStatus: StudentVerificationStatus.none,
      );
      try {
        await ref.set({...profile.toMap(), 'activeBookings': 0});
      } on FirebaseException {
        throw const AccountException('Your profile could not be saved.');
      }
      snapshot = await ref.get();
    }

    if (_auth.currentUser?.uid != user.uid) return;
    await _cancelWatches();
    _currentUser = UserModel.fromMap(snapshot.data()!);
    _isAdmin = admin;
    restoreError = null;
    _profileWatch = ref.snapshots().listen((doc) {
      final data = doc.data();
      if (data == null || _auth.currentUser?.uid != user.uid) return;
      _currentUser = UserModel.fromMap(data);
      notifyListeners();
    }, onError: (Object _) {});
    _adminWatch = _db.collection('admins').doc(user.uid).snapshots().listen((
      doc,
    ) {
      if (_auth.currentUser?.uid != user.uid) return;
      _isAdmin = doc.exists;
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
        await _closeAccount();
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
      final user = result.user!;
      try {
        await _openAccount(user, name: name, phone: phone);
      } catch (_) {
        await _auth.signOut();
        await _closeAccount();
        throw const AccountException(
          'Your account was created. Sign in to finish setting up your profile.',
        );
      }
      try {
        await user.sendEmailVerification();
      } on FirebaseAuthException {
        // The profile banner lets the user resend the email.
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
    try {
      await _profileRef(user.id).update({'name': name, 'phone': phone});
    } on FirebaseException {
      throw const AccountException('Your profile could not be saved.');
    }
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

  /// Called once the Firebase account has been deleted.
  Future<void> closeAfterAccountDeletion() => _closeAccount();

  Future<void> _cancelWatches() async {
    await _profileWatch?.cancel();
    await _adminWatch?.cancel();
    _profileWatch = null;
    _adminWatch = null;
  }

  Future<void> _closeAccount() async {
    await _cancelWatches();
    _currentUser = null;
    _isAdmin = false;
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
