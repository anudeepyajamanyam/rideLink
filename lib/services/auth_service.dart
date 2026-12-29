import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/security/secure_kv_store.dart';
import '../data/services/silent_sos_audio_service.dart';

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
  Future<bool> confirmPasswordReset({
    required String token,
    required String newPassword,
  });
  Future<void> signOut();
  Future<void> deleteAccountAndLocalData();
}

/// Auth client backed by the open-source Alongside FastAPI + PostgreSQL server.
/// - Stores JWT securely in Android Keystore AES-256-GCM (`SecureKvStore`) with
///   automatic one-time migration from legacy plaintext SharedPreferences.
/// - Validates email format and JWT `exp` on startup.
/// - Falls back cleanly to a local offline profile when [apiBaseUrl] is empty.
class AppRiderAuthService extends ChangeNotifier implements RiderAuthService {
  AppRiderAuthService({
    this.apiBaseUrl = '',
    http.Client? client,
    SecureKvStore? secureStore,
    SilentSosAudioService? audioService,
  })  : _client = client ?? http.Client(),
        _secureStore = secureStore ?? AndroidSecureKvStore(),
        _audioService = audioService ?? AndroidSilentSosAudioService();

  static const _keyEmail = 'alongside_auth_email';
  static const _keyName = 'alongside_auth_name';
  static const _keyUid = 'alongside_auth_uid';
  static const _keySignedIn = 'alongside_auth_signed_in';
  static const _keyToken = 'alongside_auth_jwt';
  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final String apiBaseUrl;
  final http.Client _client;
  final SecureKvStore _secureStore;
  final SilentSosAudioService _audioService;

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

  bool _isValidEmail(String email) => _emailRegex.hasMatch(email.trim());

  /// Returns `true` if a JWT has an `exp` claim that is already in the past.
  static bool isJwtExpired(String? token) {
    if (token == null || token.trim().isEmpty) return true;
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)))
          as Map<String, dynamic>;
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return false;
      return DateTime.now().millisecondsSinceEpoch >= exp * 1000;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final signedIn = prefs.getBool(_keySignedIn) ?? false;
      final email = prefs.getString(_keyEmail);
      final name = prefs.getString(_keyName) ?? 'Rider';
      final uid = prefs.getString(_keyUid) ?? 'local-rider';

      // Prefer encrypted SecureKvStore; one-time migrate any legacy plaintext JWT.
      var token = await _secureStore.read(_keyToken);
      if (token == null || token.isEmpty) {
        final legacy = prefs.getString(_keyToken);
        if (legacy != null && legacy.isNotEmpty) {
          token = legacy;
          await _secureStore.write(_keyToken, legacy);
          await prefs.remove(_keyToken);
        }
      }

      if (_hasServer && (token ?? '').isNotEmpty && isJwtExpired(token)) {
        await signOut();
        return;
      }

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
    if (!_isValidEmail(cleanEmail) || password.length < 6) {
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
    final cleanName = displayName.trim();
    if (cleanName.isEmpty) {
      _lastError = 'Please enter your name.';
      notifyListeners();
      return false;
    }
    if (!_isValidEmail(cleanEmail) || password.length < 6) {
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
                'rider_type': 'solo',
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
    final cleanEmail = email.trim().toLowerCase();
    if (!_isValidEmail(cleanEmail)) {
      _lastError = 'Enter a valid email address first.';
      notifyListeners();
      return false;
    }
    if (!_hasServer) {
      _lastError =
          'Self-service password reset email is not configured on the API server yet.';
      notifyListeners();
      return false;
    }

    try {
      final resp = await _client
          .post(
            _uri('/v1/auth/forgot-password'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'email': cleanEmail}),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode == 200) {
        return true;
      }
      _lastError = _extractError(resp.body) ??
          'Password reset failed (HTTP ${resp.statusCode}).';
      notifyListeners();
      return false;
    } catch (_) {
      _lastError = 'Could not reach server to send reset email.';
      notifyListeners();
      return false;
    }
  }

  @override
  Future<bool> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async {
    _lastError = null;
    if (token.trim().isEmpty || newPassword.length < 6) {
      _lastError = 'Enter the reset token and a new password (6+ characters).';
      notifyListeners();
      return false;
    }
    if (!_hasServer) {
      _lastError = 'API server is not configured.';
      notifyListeners();
      return false;
    }
    try {
      final resp = await _client
          .post(
            _uri('/v1/auth/reset-password'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'token': token.trim(),
              'new_password': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode == 200) {
        return true;
      }
      _lastError = _extractError(resp.body) ??
          'Invalid or expired reset token (HTTP ${resp.statusCode}).';
      notifyListeners();
      return false;
    } catch (_) {
      _lastError = 'Could not reach server to reset password.';
      notifyListeners();
      return false;
    }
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
      await _secureStore.delete(_keyToken);
    } catch (_) {}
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
    _lastError = null;
    final token = _account.accessToken;
    if (_hasServer && token != null && token.isNotEmpty) {
      try {
        final resp = await _client
            .delete(
              _uri('/v1/auth/me'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 15));
        if (resp.statusCode != 204 &&
            resp.statusCode != 200 &&
            resp.statusCode != 404) {
          _lastError =
              _extractError(resp.body) ??
              'Server could not delete account (HTTP ${resp.statusCode}). Local data was kept.';
          notifyListeners();
          throw StateError(_lastError!);
        }
      } catch (e) {
        if (e is StateError) rethrow;
        _lastError =
            'Could not reach server to delete account. Local data was kept.';
        notifyListeners();
        throw StateError(_lastError!);
      }
    }

    // Wipe encrypted Keystore data (JWT, emergency card, garage, check-in).
    for (final key in const [
      _keyToken,
      'alongside_emergency_card_enc_v2',
      'alongside_garage_vault_enc_v1',
      'alongside_active_checkin_v1',
    ]) {
      try {
        await _secureStore.delete(key);
      } catch (_) {}
    }

    // Wipe saved Silent SOS audio recordings.
    try {
      final clips = await _audioService.listRecordings();
      for (final clip in clips) {
        await _audioService.deleteRecording(clip.path);
      }
    } catch (_) {}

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
      if (_account.accessToken != null && _account.accessToken!.isNotEmpty) {
        await _secureStore.write(_keyToken, _account.accessToken!);
      }
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySignedIn, _account.isSignedIn);
      if (_account.email != null) {
        await prefs.setString(_keyEmail, _account.email!);
      }
      await prefs.setString(_keyName, _account.displayName);
      await prefs.setString(_keyUid, _account.uid);
      await prefs.remove(_keyToken); // Never leave plaintext JWT in prefs.
    } catch (_) {}
  }

  String? _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return null;
  }
}
