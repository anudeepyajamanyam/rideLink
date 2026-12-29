import 'dart:convert';
import 'package:http/http.dart' as http;

class NominatimPlace {
  const NominatimPlace({
    required this.displayName,
    required this.shortName,
    required this.lat,
    required this.lon,
  });

  final String displayName;
  final String shortName;
  final double lat;
  final double lon;
}

/// Free OpenStreetMap Nominatim place autocomplete (no API key required).
class NominatimService {
  NominatimService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<NominatimPlace>> search(String query, {int limit = 5}) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return const [];
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': trimmed,
        'format': 'json',
        'limit': '$limit',
        'addressdetails': '0',
      });
      final resp = await _client
          .get(
            uri,
            headers: const {'User-Agent': 'Alongside/1.0 (https://alongside.app)'},
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return const [];
      final raw = jsonDecode(resp.body) as List;
      return raw.map((item) {
        final m = Map<String, dynamic>.from(item as Map);
        final display = m['display_name']?.toString() ?? '';
        final parts = display.split(',');
        final short = parts.take(2).map((p) => p.trim()).join(', ');
        return NominatimPlace(
          displayName: display,
          shortName: short.isEmpty ? display : short,
          lat: double.tryParse(m['lat']?.toString() ?? '') ?? 0,
          lon: double.tryParse(m['lon']?.toString() ?? '') ?? 0,
        );
      }).where((p) => p.displayName.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }
}
