import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RiderAccount {
  const RiderAccount({
    required this.uid,
    required this.displayName,
    this.email,
    required this.isSignedIn,
    required this.isFirebaseBacked,
  });

  final String uid;
  final String displayName;
  final String? email;
  final bool isSignedIn;
  final bool isFirebaseBacked;
}

abstract interface class RiderAuthService extends ChangeNotifier {
  RiderAccount get account;
  String? get lastError;

  Future<void> initialize();
  Future<bool> signInWithEmail({
    required String email,
    required String password,
  });
  Future<bool> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  });
  Future<bool> sendPasswordResetEmail(String email);
  Future<void> signOut();
  Future<void> deleteAccountAndLocalData();
}

class AppRiderAuthService extends ChangeNotifier implements RiderAuthService {
  AppRiderAuthService({FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth;

  static const _keyEmail = 'alongside_auth_email';
  static const _keyName = 'alongside_auth_name';
  static const _keyUid = 'alongside_auth_uid';
  static const _keySignedIn = 'alongside_auth_signed_in';

  final FirebaseAuth? _firebaseAuth;

  RiderAccount _account = const RiderAccount(
    uid: 'local-rider',
    displayName: 'Rider',
    isSignedIn: false,
    isFirebaseBacked: false,
  );
  @override
  RiderAccount get account => _account;

  String? _lastError;
  @override
  String? get lastError => _lastError;

  @override
  Future<void> initialize() async {
    final auth = _firebaseAuth;
    if (auth != null) {
      final user = auth.currentUser;
      if (user != null && !user.isAnonymous) {
        _account = RiderAccount(
          uid: user.uid,
          displayName: user.displayName ?? user.email?.split('@').first ?? 'Rider',
          email: user.email,
          isSignedIn: true,
          isFirebaseBacked: true,
        );
        notifyListeners();
        return;
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final signedIn = prefs.getBool(_keySignedIn) ?? false;
      final email = prefs.getString(_keyEmail);
      final name = prefs.getString(_keyName) ?? 'Rider';
      final uid = prefs.getString(_keyUid) ?? 'local-rider';
      _account = RiderAccount(
        uid: uid,
        displayName: name,
        email: email,
        isSignedIn: signedIn,
        isFirebaseBacked: auth != null,
      );
      notifyListeners();
    } catch (_) {}
  }

  @override
  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _lastError = null;
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || password.length < 6) {
      _lastError = 'Enter a valid email and password (6+ characters).';
      notifyListeners();
      return false;
    }

    final auth = _firebaseAuth;
    if (auth != null) {
      try {
        final cred = await auth.signInWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final u = cred.user;
        _account = RiderAccount(
          uid: u?.uid ?? 'firebase-user',
          displayName: u?.displayName ?? cleanEmail.split('@').first,
          email: cleanEmail,
          isSignedIn: true,
          isFirebaseBacked: true,
        );
        await _persistLocal();
        notifyListeners();
        return true;
      } on FirebaseAuthException catch (e) {
        _lastError = e.message ?? 'Sign in failed';
        notifyListeners();
        return false;
      } catch (e) {
        _lastError = 'Sign in failed: $e';
        notifyListeners();
        return false;
      }
    }

    // Local fallback when Firebase is not configured
    _account = RiderAccount(
      uid: 'rider-${cleanEmail.hashCode.abs()}',
      displayName: cleanEmail.split('@').first,
      email: cleanEmail,
      isSignedIn: true,
      isFirebaseBacked: false,
    );
    await _persistLocal();
    notifyListeners();
    return true;
  }

  @override
  Future<bool> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _lastError = null;
    final cleanEmail = email.trim();
    final cleanName =
        displayName.trim().isEmpty ? cleanEmail.split('@').first : displayName.trim();
    if (cleanEmail.isEmpty || password.length < 6) {
      _lastError = 'Enter a valid email and password (6+ characters).';
      notifyListeners();
      return false;
    }

    final auth = _firebaseAuth;
    if (auth != null) {
      try {
        final cred = await auth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        await cred.user?.updateDisplayName(cleanName);
        _account = RiderAccount(
          uid: cred.user?.uid ?? 'firebase-user',
          displayName: cleanName,
          email: cleanEmail,
          isSignedIn: true,
          isFirebaseBacked: true,
        );
        await _persistLocal();
        notifyListeners();
        return true;
      } on FirebaseAuthException catch (e) {
        _lastError = e.message ?? 'Registration failed';
        notifyListeners();
        return false;
      } catch (e) {
        _lastError = 'Registration failed: $e';
        notifyListeners();
        return false;
      }
    }

    _account = RiderAccount(
      uid: 'rider-${cleanEmail.hashCode.abs()}',
      displayName: cleanName,
      email: cleanEmail,
      isSignedIn: true,
      isFirebaseBacked: false,
    );
    await _persistLocal();
    notifyListeners();
    return true;
  }

  @override
  Future<bool> sendPasswordResetEmail(String email) async {
    _lastError = null;
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      _lastError = 'Enter a valid email address first.';
      notifyListeners();
      return false;
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      _lastError =
          'Password reset requires Firebase Auth (configure google-services.json).';
      notifyListeners();
      return false;
    }

    try {
      await auth.sendPasswordResetEmail(email: cleanEmail);
      return true;
    } on FirebaseAuthException catch (e) {
      _lastError = e.message ?? 'Could not send password reset email.';
      notifyListeners();
      return false;
    } catch (e) {
      _lastError = 'Could not send password reset email: $e';
      notifyListeners();
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuth?.signOut();
    } catch (_) {}
    _account = RiderAccount(
      uid: 'local-rider',
      displayName: 'Rider',
      isSignedIn: false,
      isFirebaseBacked: _firebaseAuth != null,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySignedIn, false);
    } catch (_) {}
    notifyListeners();
  }

  @override
  Future<void> deleteAccountAndLocalData() async {
    try {
      await _firebaseAuth?.currentUser?.delete();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}
    _account = RiderAccount(
      uid: 'local-rider',
      displayName: 'Rider',
      isSignedIn: false,
      isFirebaseBacked: _firebaseAuth != null,
    );
    notifyListeners();
  }

  Future<void> _persistLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySignedIn, _account.isSignedIn);
      if (_account.email != null) {
        await prefs.setString(_keyEmail, _account.email!);
      }
      await prefs.setString(_keyName, _account.displayName);
      await prefs.setString(_keyUid, _account.uid);
    } catch (_) {}
  }
}
