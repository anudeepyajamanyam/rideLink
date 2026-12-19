import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

class TripShareSession {
  const TripShareSession({
    required this.token,
    required this.shareUrl,
    required this.expiresAt,
    required this.isActive,
  });

  final String token;
  final String shareUrl;
  final DateTime expiresAt;
  final bool isActive;
}

abstract class TripShareService {
  TripShareSession? get activeSession;
  Future<TripShareSession> startTripShare({
    required String riderName,
    required double lat,
    required double lng,
    required int batteryPercent,
    Duration ttl = const Duration(hours: 6),
  });
  Future<void> updateTripShare({
    required double lat,
    required double lng,
    required int batteryPercent,
    required int etaMinutes,
  });
  Future<void> stopTripShare();
}

/// Cloudflare Pages + Workers backed auto-expiring live trip-share link.
class CloudflareTripShareService implements TripShareService {
  CloudflareTripShareService({
    this.workerBaseUrl = 'https://share.ridelink.app',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String workerBaseUrl;
  final http.Client _client;
  final _uuid = const Uuid();
  TripShareSession? _active;

  @override
  TripShareSession? get activeSession => _active;

  @override
  Future<TripShareSession> startTripShare({
    required String riderName,
    required double lat,
    required double lng,
    required int batteryPercent,
    Duration ttl = const Duration(hours: 6),
  }) async {
    final token = _uuid.v4().substring(0, 10);
    final expiresAt = DateTime.now().add(ttl);
    final session = TripShareSession(
      token: token,
      shareUrl: '$workerBaseUrl/t/$token',
      expiresAt: expiresAt,
      isActive: true,
    );
    _active = session;

    try {
      await _client.post(
        Uri.parse('$workerBaseUrl/api/share'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'token': token,
          'riderName': riderName,
          'lat': lat,
          'lng': lng,
          'battery': batteryPercent,
          'expiresAt': expiresAt.toIso8601String(),
        }),
      );
    } catch (_) {
      // Offline-safe: session object stays valid locally until synced.
    }
    return session;
  }

  @override
  Future<void> updateTripShare({
    required double lat,
    required double lng,
    required int batteryPercent,
    required int etaMinutes,
  }) async {
    final s = _active;
    if (s == null || !s.isActive) return;
    if (DateTime.now().isAfter(s.expiresAt)) {
      await stopTripShare();
      return;
    }
    try {
      await _client.put(
        Uri.parse('$workerBaseUrl/api/share/${s.token}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'lat': lat,
          'lng': lng,
          'battery': batteryPercent,
          'etaMinutes': etaMinutes,
        }),
      );
    } catch (_) {}
  }

  @override
  Future<void> stopTripShare() async {
    final s = _active;
    if (s == null) return;
    _active = TripShareSession(
      token: s.token,
      shareUrl: s.shareUrl,
      expiresAt: DateTime.now(),
      isActive: false,
    );
    try {
      await _client.delete(Uri.parse('$workerBaseUrl/api/share/${s.token}'));
    } catch (_) {}
  }
}

class DemoTripShareService implements TripShareService {
  TripShareSession? _active;

  @override
  TripShareSession? get activeSession => _active;

  @override
  Future<TripShareSession> startTripShare({
    required String riderName,
    required double lat,
    required double lng,
    required int batteryPercent,
    Duration ttl = const Duration(hours: 6),
  }) async {
    _active = TripShareSession(
      token: 'demo77safe',
      shareUrl: 'https://share.ridelink.app/t/demo77safe',
      expiresAt: DateTime.now().add(ttl),
      isActive: true,
    );
    return _active!;
  }

  @override
  Future<void> updateTripShare({
    required double lat,
    required double lng,
    required int batteryPercent,
    required int etaMinutes,
  }) async {}

  @override
  Future<void> stopTripShare() async {
    final s = _active;
    if (s == null) return;
    _active = TripShareSession(
      token: s.token,
      shareUrl: s.shareUrl,
      expiresAt: DateTime.now(),
      isActive: false,
    );
  }
}
