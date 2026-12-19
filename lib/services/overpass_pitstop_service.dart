import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

enum PitstopType { fuel, pitStop }

class PitstopCandidate {
  const PitstopCandidate({
    required this.id,
    required this.name,
    required this.type,
    required this.lat,
    required this.lon,
    required this.distanceMeters,
    this.subtitle = '',
  });

  final String id;
  final String name;
  final PitstopType type;
  final double lat;
  final double lon;
  final double distanceMeters;
  final String subtitle;

  String get distanceLabel {
    if (distanceMeters >= 1000) {
      return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
    }
    return '${distanceMeters.round()} m';
  }
}

/// Queries the free OpenStreetMap Overpass API for nearby petrol pumps (5 km)
/// and tea stalls / cafes / restaurants (3 km), sorted by distance.
class OverpassPitstopService {
  OverpassPitstopService({http.Client? client})
      : _client = client ?? http.Client();

  static const _endpoint = 'https://overpass-api.de/api/interpreter';
  final http.Client _client;

  Future<List<PitstopCandidate>> fetchNearestFuelStops({
    required double lat,
    required double lon,
    int limit = 5,
  }) async {
    final query =
        '[out:json][timeout:10];node["amenity"="fuel"](around:5000,$lat,$lon);out body;';
    return _queryOverpass(
      query: query,
      originLat: lat,
      originLon: lon,
      type: PitstopType.fuel,
      fallbackName: 'Petrol Pump',
      limit: limit,
    );
  }

  Future<List<PitstopCandidate>> fetchNearestPitStops({
    required double lat,
    required double lon,
    int limit = 5,
  }) async {
    final query =
        '[out:json][timeout:10];(node["amenity"~"cafe|restaurant|fast_food"](around:3000,$lat,$lon);node["shop"="tea"](around:3000,$lat,$lon););out body;';
    return _queryOverpass(
      query: query,
      originLat: lat,
      originLon: lon,
      type: PitstopType.pitStop,
      fallbackName: 'Tea & Food Stop',
      limit: limit,
    );
  }

  Future<List<PitstopCandidate>> _queryOverpass({
    required String query,
    required double originLat,
    required double originLon,
    required PitstopType type,
    required String fallbackName,
    required int limit,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse(_endpoint),
            headers: const {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'RiderComms/1.0 (OpenStreetMap Overpass)',
            },
            body: {'data': query},
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final elements = (decoded['elements'] as List?) ?? const [];

      final results = <PitstopCandidate>[];
      for (final raw in elements) {
        final node = Map<String, dynamic>.from(raw as Map);
        final nLat = (node['lat'] as num?)?.toDouble();
        final nLon = (node['lon'] as num?)?.toDouble();
        if (nLat == null || nLon == null) continue;

        final tags = node['tags'] is Map
            ? Map<String, dynamic>.from(node['tags'] as Map)
            : <String, dynamic>{};
        final name = (tags['name'] as String?)?.trim().isNotEmpty == true
            ? (tags['name'] as String).trim()
            : (tags['brand'] as String?)?.trim().isNotEmpty == true
                ? (tags['brand'] as String).trim()
                : fallbackName;
        final subtitle = (tags['brand'] as String?) ??
            (tags['amenity'] as String?) ??
            (tags['shop'] as String?) ??
            '';

        final dist = haversineMeters(originLat, originLon, nLat, nLon);
        results.add(
          PitstopCandidate(
            id: node['id']?.toString() ?? '${nLat}_$nLon',
            name: name,
            type: type,
            lat: nLat,
            lon: nLon,
            distanceMeters: dist,
            subtitle: subtitle,
          ),
        );
      }

      results.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
      return results.take(limit).toList();
    } catch (_) {
      return const [];
    }
  }

  static double haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = _toRad(lat2 - lat1);
    final dLon = _toRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return earthRadiusM * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _toRad(double deg) => deg * (math.pi / 180.0);
}
