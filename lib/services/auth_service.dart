import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_profile.dart';
import '../models/user_role.dart';

/// Wraps Firebase Auth and Google Sign-In.
/// Authentication failures use [AuthException] with a user-friendly message.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final _auth = FirebaseAuth.instance;
  final _google = GoogleSignIn.instance;
  final _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Signs in with email and password.
  Future<User> signInWithEmail(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _ensureActive(cred.user);
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromCode(e.code);
    }
  }

  /// Signs in with Google and ensures every account has a role profile.
  /// Returns null when the user cancels the account picker.
  Future<UserProfile?> signInWithGoogle() async {
    try {
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthException('Google sign-in failed. Try again.');
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final cred = await _auth.signInWithCredential(credential);
      final fbUser = cred.user;
      if (fbUser == null) {
        throw const AuthException('Google sign-in failed. Try again.');
      }

      final userRef = _db.collection('users').doc(fbUser.uid);
      final snapshot = await userRef.get();
      final data = snapshot.data();
      if (snapshot.exists && data != null) {
        final profile = UserProfile.fromJson({...data, 'uid': fbUser.uid});
        if (!profile.active) {
          await _auth.signOut();
          throw const AuthException(
            'This account has been deactivated. Contact the station owner.',
          );
        }
        return profile;
      }

      final profile = UserProfile(
        uid: fbUser.uid,
        name: fbUser.displayName?.trim() ?? '',
        email: fbUser.email ?? '',
        phone: '',
        address: '',
        role: UserRole.customer,
        createdAt: DateTime.now(),
      );
      final batch = _db.batch();
      batch.set(userRef, profile.toJson());
      batch.set(_db.collection('customers').doc(fbUser.uid), {
        'name': profile.name,
        'phone': '',
        'address': '',
        'orders': 0,
        'balance': 0,
        'gallons': 0,
      });
      await batch.commit();
      return profile;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw const AuthException(
        'Google sign-in failed. Check your connection and try again.',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromCode(e.code);
    }
  }

  /// Creates a new user with email and password.
  Future<User> createUserWithEmail(String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromCode(e.code);
    }
  }

  Future<void> signOut() async {
    try {
      await _google.signOut();
    } finally {
      await _auth.signOut();
    }
  }

  Future<void> _ensureActive(User? user) async {
    if (user == null) return;
    final snapshot = await _db.collection('users').doc(user.uid).get();
    if (snapshot.exists && (snapshot.data()?['active'] as bool?) == false) {
      await _auth.signOut();
      throw const AuthException(
        'This account has been deactivated. Contact the station owner.',
      );
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromCode(e.code);
    }
  }
}

/// Authentication error.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  factory AuthException.fromCode(String code) {
    final message = switch (code) {
      'user-not-found' => 'No account found with this email address.',
      'wrong-password' => 'Incorrect password. Please try again.',
      'invalid-credential' => 'Incorrect email or password.',
      'email-already-in-use' => 'This email address is already registered.',
      'weak-password' => 'Password is too weak. Use at least 8 characters.',
      'invalid-email' => 'Please enter a valid email address.',
      'user-disabled' => 'This account has been disabled.',
      'too-many-requests' =>
        'Too many attempts. Please wait a moment and try again.',
      'network-request-failed' => 'No internet connection.',
      'account-exists-with-different-credential' => 'An account already exists with this email. Log in with your password instead.',
      _ => 'An unexpected error occurred. Please try again.',
    };
    return AuthException(message);
  }

  static String messageFor(Object error) {
    if (error is AuthException) return error.message;
    if (error is FirebaseAuthException) {
      return AuthException.fromCode(error.code).message;
    }
    return 'Something went wrong. Please try again.';
  }

  @override
  String toString() => message;
}
