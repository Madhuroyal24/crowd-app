import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Sign In with Email & Password (non-blocking Firestore merge)
  Future<UserCredential> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );
    final user = credential.user;
    if (user != null) {
      // Do not fail login if Firestore document didn't exist yet or is offline
      _db.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'email': user.email ?? email.trim(),
        'name': user.displayName ?? email.split('@').first,
        'lastLogin': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((_) {});
    }
    return credential;
  }

  /// Register with Email & Password
  Future<UserCredential> registerWithEmail({
    required String name,
    required String email,
    required String password,
    String phone = '',
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );

    final user = credential.user;
    if (user != null) {
      await user.updateDisplayName(name.trim());
      final userModel = UserModel(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        profileImage: '',
        createdAt: DateTime.now(),
        lastLogin: DateTime.now(),
        favoriteLocations: [],
        notificationEnabled: true,
      );

      _db
          .collection('users')
          .doc(user.uid)
          .set(userModel.toMap(), SetOptions(merge: true))
          .catchError((_) {});
    }
    return credential;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<UserModel?> getUserProfile(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return UserModel.fromMap(doc.data()!, doc.id);
      }
    } catch (_) {}
    return null;
  }

  Stream<UserModel?> streamUserProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        return UserModel.fromMap(snapshot.data()!, snapshot.id);
      }
      return null;
    });
  }

  /// Update Profile safely with merge & FirebaseAuth displayName sync
  Future<void> updateUserProfile(
    String uid, {
    String? name,
    String? phone,
    String? profileImage,
    bool? notificationEnabled,
  }) async {
    final Map<String, dynamic> updates = {};
    if (name != null) {
      updates['name'] = name;
      try {
        await _auth.currentUser?.updateDisplayName(name);
      } catch (_) {}
    }
    if (phone != null) updates['phone'] = phone;
    if (profileImage != null) updates['profileImage'] = profileImage;
    if (notificationEnabled != null) {
      updates['notificationEnabled'] = notificationEnabled;
    }

    if (updates.isNotEmpty) {
      await _db
          .collection('users')
          .doc(uid)
          .set(updates, SetOptions(merge: true));
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
