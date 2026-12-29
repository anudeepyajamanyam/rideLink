import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class RiderAccount {
  const RiderAccount({
    required this.uid,
    required this.displayName,
    this.email,
    required this.isSignedIn,
    required this.isServerBacked,
    this.accessToken,
  });

  final String uid;
  final String displayName;
  final String? email;
  final bool isSignedIn;
  final bool isServerBacked;
  final String? accessToken;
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

/// Auth client backed by the open-source Alongside FastAPI + PostgreSQL server.
/// Falls back cleanly to a local offline profile when [apiBaseUrl] is empty.
class AppRiderAuthService extends ChangeNotifier implements RiderAuthService {
  AppRiderAuthService({
    this.apiBaseUrl = '',
    http.Client? client,
  }) : _client = client ?? http.Client();

  static const _keyEmail = 'alongside_auth_email';
  static const _keyName = 'alongside_auth_name';
  static const _keyUid = 'alongside_auth_uid';
  static const _keySignedIn = 'alongside_auth_signed_in';
  static const _keyToken = 'alongside_auth_jwt';

  final String apiBaseUrl;
  final http.Client _client;

  bool get _hasServer => apiBaseUrl.trim().isNotEmpty;

  RiderAccount _account = const RiderAccount(
    uid: 'local-rider',
    displayName: 'Rider',
    isSignedIn: false,
    isServerBacked: false,
  );
  @override
  RiderAccount get account => _account;

  String? _lastError;
  @override
  String? get lastError => _lastError;

  Uri _uri(String path) => Uri.parse('${apiBaseUrl.trim()}$path');

  @override
  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final signedIn = prefs.getBool(_keySignedIn) ?? false;
      final email = prefs.getString(_keyEmail);
      final name = prefs.getString(_keyName) ?? 'Rider';
      final uid = prefs.getString(_keyUid) ?? 'local-rider';
      final token = prefs.getString(_keyToken);
      _account = RiderAccount(
        uid: uid,
        displayName: name,
        email: email,
        isSignedIn: signedIn,
        isServerBacked: _hasServer && (token ?? '').isNotEmpty,
        accessToken: token,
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
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.length < 6) {
      _lastError = 'Enter a valid email and password (6+ characters).';
      notifyListeners();
      return false;
    }

    if (_hasServer) {
      try {
        final resp = await _client
            .post(
              _uri('/v1/auth/login'),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'email': cleanEmail,
                'password': password,
              }),
            )
            .timeout(const Duration(seconds: 25));

        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final user = data['user'] as Map<String, dynamic>? ?? const {};
          _account = RiderAccount(
            uid: user['id']?.toString() ?? 'user',
            displayName: user['display_name']?.toString() ??
                cleanEmail.split('@').first,
            email: cleanEmail,
            isSignedIn: true,
            isServerBacked: true,
            accessToken: data['access_token']?.toString(),
          );
          await _persistLocal();
          notifyListeners();
          return true;
        }
        final errBody = _extractError(resp.body);
        _lastError = errBody ?? 'Invalid email or password.';
        notifyListeners();
        return false;
      } catch (e) {
        _lastError = 'Could not reach server. Try again or continue offline.';
        notifyListeners();
        return false;
      }
    }

    _account = RiderAccount(
      uid: 'rider-${cleanEmail.hashCode.abs()}',
      displayName: cleanEmail.split('@').first,
      email: cleanEmail,
      isSignedIn: true,
      isServerBacked: false,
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
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = displayName.trim().isEmpty
        ? cleanEmail.split('@').first
        : displayName.trim();
    if (cleanEmail.isEmpty || password.length < 6) {
      _lastError = 'Enter a valid email and password (6+ characters).';
      notifyListeners();
      return false;
    }

    if (_hasServer) {
      try {
        final resp = await _client
            .post(
              _uri('/v1/auth/register'),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'email': cleanEmail,
                'password': password,
                'display_name': cleanName,
              }),
            )
            .timeout(const Duration(seconds: 25));

        if (resp.statusCode == 201 || resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final user = data['user'] as Map<String, dynamic>? ?? const {};
          _account = RiderAccount(
            uid: user['id']?.toString() ?? 'user',
            displayName: user['display_name']?.toString() ?? cleanName,
            email: cleanEmail,
            isSignedIn: true,
            isServerBacked: true,
            accessToken: data['access_token']?.toString(),
          );
          await _persistLocal();
          notifyListeners();
          return true;
        }
        final errBody = _extractError(resp.body);
        _lastError = errBody ?? 'Registration failed (HTTP ${resp.statusCode}).';
        notifyListeners();
        return false;
      } catch (e) {
        _lastError = 'Could not reach server. Try again or continue offline.';
        notifyListeners();
        return false;
      }
    }

    _account = RiderAccount(
      uid: 'rider-${cleanEmail.hashCode.abs()}',
      displayName: cleanName,
      email: cleanEmail,
      isSignedIn: true,
      isServerBacked: false,
    );
    await _persistLocal();
    notifyListeners();
    return true;
  }

  @override
  Future<bool> sendPasswordResetEmail(String email) async {
    _lastError = null;
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty ||
        !cleanEmail.contains('@') ||
        !cleanEmail.contains('.')) {
      _lastError = 'Enter a valid email address first.';
      notifyListeners();
      return false;
    }

    _lastError =
        'Self-service password reset email is not configured on the API server yet.';
    notifyListeners();
    return false;
  }

  @override
  Future<void> signOut() async {
    _account = const RiderAccount(
      uid: 'local-rider',
      displayName: 'Rider',
      isSignedIn: false,
      isServerBacked: false,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySignedIn, false);
      await prefs.remove(_keyToken);
      await prefs.remove(_keyEmail);
      await prefs.remove(_keyName);
      await prefs.remove(_keyUid);
    } catch (_) {}
    notifyListeners();
  }

  @override
  Future<void> deleteAccountAndLocalData() async {
    final token = _account.accessToken;
    if (_hasServer && token != null && token.isNotEmpty) {
      try {
        await _client
            .delete(
              Uri.parse('${apiBaseUrl.replaceAll(RegExp(r'/$'), '')}/v1/auth/me'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 15));
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}
    _account = const RiderAccount(
      uid: 'local-rider',
      displayName: 'Rider',
      isSignedIn: false,
      isServerBacked: false,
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
      if (_account.accessToken != null) {
        await prefs.setString(_keyToken, _account.accessToken!);
      }
    } catch (_) {}
  }

  String? _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return null;
  }
}
