import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';

enum AuthStatus { uninitialized, authenticated, unauthenticated, loading }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  AuthStatus _status = AuthStatus.uninitialized;
  User? _firebaseUser;
  UserModel? _userModel;
  String? _errorMessage;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<UserModel?>? _profileSub;

  AuthStatus get status => _status;
  User? get firebaseUser => _firebaseUser;
  UserModel? get userModel => _userModel;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated =>
      _status == AuthStatus.authenticated && _firebaseUser != null;

  AuthProvider() {
    _init();
  }

  UserModel _fallbackModelFromFirebaseUser(User user) {
    final fallbackName = (user.displayName != null && user.displayName!.trim().isNotEmpty)
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'User');
    return UserModel(
      uid: user.uid,
      name: fallbackName,
      email: user.email ?? '',
      phone: user.phoneNumber ?? '',
      profileImage: user.photoURL ?? '',
      createdAt: user.metadata.creationTime ?? DateTime.now(),
      lastLogin: DateTime.now(),
      favoriteLocations: const [],
      notificationEnabled: true,
    );
  }

  void _init() {
    _authSub?.cancel();
    _authSub = _authService.authStateChanges.listen((User? user) {
      _profileSub?.cancel();
      if (user == null) {
        _firebaseUser = null;
        _userModel = null;
        _status = AuthStatus.unauthenticated;
        notifyListeners();
      } else {
        _firebaseUser = user;
        _userModel ??= _fallbackModelFromFirebaseUser(user);
        _status = AuthStatus.authenticated;
        notifyListeners();

        _profileSub = _authService.streamUserProfile(user.uid).listen(
          (model) {
            if (model != null) {
              _userModel = model;
              notifyListeners();
            }
          },
          onError: (_) {
            // Keep FirebaseAuth fallback model active if Firestore rules/offline block stream
          },
        );
      }
    });
  }

  Future<bool> signIn(String email, String password) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      final cred = await _authService.signInWithEmail(email, password);
      if (cred.user != null) {
        _firebaseUser = cred.user;
        _userModel = _fallbackModelFromFirebaseUser(cred.user!);
        _status = AuthStatus.authenticated;
        notifyListeners();
      }
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _getAuthErrorMessage(e.code);
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred. Please try again.';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String phone = '',
  }) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      final cred = await _authService.registerWithEmail(
        name: name,
        email: email,
        password: password,
        phone: phone,
      );
      if (cred.user != null) {
        _firebaseUser = cred.user;
        _userModel = UserModel(
          uid: cred.user!.uid,
          name: name.trim(),
          email: email.trim(),
          phone: phone.trim(),
          createdAt: DateTime.now(),
          lastLogin: DateTime.now(),
        );
        _status = AuthStatus.authenticated;
        notifyListeners();
      }
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _getAuthErrorMessage(e.code);
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Failed to register account. Please try again.';
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProfile({
    required String name,
    required String phone,
    required bool notificationEnabled,
  }) async {
    final user = _firebaseUser;
    if (user == null) return false;

    try {
      await _authService.updateUserProfile(
        user.uid,
        name: name.trim(),
        phone: phone.trim(),
        notificationEnabled: notificationEnabled,
      );
    } catch (_) {
      // Update local model even if Firestore is momentarily offline
    }

    if (_userModel != null) {
      _userModel = UserModel(
        uid: _userModel!.uid,
        name: name.trim(),
        email: _userModel!.email,
        phone: phone.trim(),
        profileImage: _userModel!.profileImage,
        createdAt: _userModel!.createdAt,
        lastLogin: _userModel!.lastLogin,
        favoriteLocations: _userModel!.favoriteLocations,
        notificationEnabled: notificationEnabled,
      );
    }
    notifyListeners();
    return true;
  }

  Future<bool> resetPassword(String email) async {
    try {
      _errorMessage = null;
      await _authService.sendPasswordResetEmail(email);
      return true;
    } catch (e) {
      _errorMessage = 'Failed to send password reset email.';
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _firebaseUser = null;
    _userModel = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  String _getAuthErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No user account found for that email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'weak-password':
        return 'The password is too weak (at least 6 characters).';
      default:
        return 'Authentication failed: $code';
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
