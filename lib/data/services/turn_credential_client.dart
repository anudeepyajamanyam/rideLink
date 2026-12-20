import 'dart:convert';
import 'package:http/http.dart' as http;

/// Time-limited TURN credentials issued by `backend/token-worker` (`POST /turn`)
/// using coturn `use-auth-secret` HMAC-SHA1.
class EphemeralTurnCredentials {
  const EphemeralTurnCredentials({
    required this.urls,
    required this.username,
    required this.credential,
    required this.expiresAt,
  });

  final List<String> urls;
  final String username;
  final String credential;
  final DateTime expiresAt;

  bool get isExpired =>
      DateTime.now().isAfter(expiresAt.subtract(const Duration(minutes: 2)));

  Map<String, dynamic> toIceServerMap() => {
        'urls': urls,
        'username': username,
        'credential': credential,
      };
}

class TurnCredentialClient {
  TurnCredentialClient({
    required this.tokenWorkerBaseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String tokenWorkerBaseUrl;
  final http.Client _client;

  Future<EphemeralTurnCredentials?> fetchCredentials({
    required String identity,
  }) async {
    if (tokenWorkerBaseUrl.trim().isEmpty) return null;
    try {
      final clean = tokenWorkerBaseUrl.replaceAll(RegExp(r'/$'), '');
      final resp = await _client.post(
        Uri.parse('$clean/turn'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'identity': identity}),
      );
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final rawUrls = data['urls'];
      final urls = rawUrls is List
          ? rawUrls.map((e) => e.toString()).toList()
          : [if (rawUrls != null) rawUrls.toString()];
      final expiresSec = (data['expiresAt'] as num?)?.toInt();
      final expiresAt = expiresSec != null
          ? DateTime.fromMillisecondsSinceEpoch(expiresSec * 1000)
          : DateTime.now().add(const Duration(hours: 1));
      return EphemeralTurnCredentials(
        urls: urls,
        username: data['username'] as String? ?? '',
        credential: data['credential'] as String? ?? '',
        expiresAt: expiresAt,
      );
    } catch (_) {
      return null;
    }
  }
}
