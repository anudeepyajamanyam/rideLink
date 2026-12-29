import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../services/overpass_pitstop_service.dart';
import 'quota_logger.dart';

enum PoiCategory {
  fuel('Petrol Pump'),
  hospital('Hospital'),
  police('Police Station'),
  mechanic('Mechanic'),
  atm('ATM'),
  food('Food / Chai');

  const PoiCategory(this.label);
  final String label;
}

class RidePoi {
  const RidePoi({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    this.isWellLitSafeStop = false,
  });

  final String id;
  final String name;
  final PoiCategory category;
  final LatLng location;
  final bool isWellLitSafeStop;
}

abstract class PoiService {
  Future<List<RidePoi>> fetchStopsNearRoute({
    required LatLng center,
    double radiusKm = 15,
  });
}

/// Fetches OSM Overpass POIs through a small VPS cache server (never querying
/// public Overpass directly from every rider's phone).
class CachedOverpassPoiService implements PoiService {
  CachedOverpassPoiService({
    required this.cacheBaseUrl,
    http.Client? client,
    OverpassPitstopService? directOverpassFallback,
  })  : _client = client ?? http.Client(),
        _directFallback = directOverpassFallback ?? OverpassPitstopService(client: client);

  final String cacheBaseUrl;
  final http.Client _client;
  final OverpassPitstopService _directFallback;
  final Map<String, List<RidePoi>> _memoryCache = {};

  @override
  Future<List<RidePoi>> fetchStopsNearRoute({
    required LatLng center,
    double radiusKm = 15,
  }) async {
    final key =
        '${center.latitude.toStringAsFixed(2)}_${center.longitude.toStringAsFixed(2)}';
    final cached = _memoryCache[key];
    if (cached != null) return cached;

    if (cacheBaseUrl.trim().isEmpty) {
      final results = await Future.wait([
        _directFallback.fetchNearestFuelStops(
          lat: center.latitude,
          lon: center.longitude,
          limit: 12,
        ),
        _directFallback.fetchNearestPitStops(
          lat: center.latitude,
          lon: center.longitude,
          limit: 12,
        ),
      ]);
      final merged = <RidePoi>[
        for (final p in results[0])
          RidePoi(
            id: p.id,
            name: p.name,
            category: PoiCategory.fuel,
            location: LatLng(p.lat, p.lon),
            isWellLitSafeStop: true,
          ),
        for (final p in results[1])
          RidePoi(
            id: p.id,
            name: p.name,
            category: PoiCategory.food,
            location: LatLng(p.lat, p.lon),
            isWellLitSafeStop: false,
          ),
      ];
      if (merged.isNotEmpty) {
        _memoryCache[key] = merged;
      }
      return merged;
    }

    if (QuotaLogger.instance.isNearLimit('overpassCache')) {
      return const [];
    }
    QuotaLogger.instance.recordCall('overpassCache');

    try {
      final cleanBase = cacheBaseUrl.replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse(
        '$cleanBase/v1/pois?lat=${center.latitude}&lng=${center.longitude}&radius_km=$radiusKm',
      );
      final resp = await _client.get(
        uri,
        headers: const {'User-Agent': 'Alongside/1.0 (https://alongside.app)'},
      );
      if (resp.statusCode != 200) return const [];
      final raw = jsonDecode(resp.body) as List;
      final pois = raw.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final catName = m['category'] as String? ?? 'fuel';
        final cat = PoiCategory.values.firstWhere(
          (c) => c.name == catName,
          orElse: () => PoiCategory.fuel,
        );
        return RidePoi(
          id: m['id']?.toString() ?? '',
          name: m['name'] as String? ?? cat.label,
          category: cat,
          location: LatLng(
            (m['lat'] as num).toDouble(),
            (m['lng'] as num).toDouble(),
          ),
          isWellLitSafeStop: cat == PoiCategory.fuel ||
              cat == PoiCategory.hospital ||
              cat == PoiCategory.police,
        );
      }).toList();
      _memoryCache[key] = pois;
      return pois;
    } catch (_) {
      return const [];
    }
  }
}

class DemoPoiService implements PoiService {
  @override
  Future<List<RidePoi>> fetchStopsNearRoute({
    required LatLng center,
    double radiusKm = 15,
  }) async {
    return const [
      RidePoi(
        id: 'poi_shell',
        name: 'Shell Highway Station (24x7)',
        category: PoiCategory.fuel,
        location: LatLng(13.2120, 77.7145),
        isWellLitSafeStop: true,
      ),
      RidePoi(
        id: 'poi_police',
        name: 'Chikkaballapur Highway Police',
        category: PoiCategory.police,
        location: LatLng(13.2650, 77.7050),
        isWellLitSafeStop: true,
      ),
      RidePoi(
        id: 'poi_hosp',
        name: 'Akash Super Speciality Hospital',
        category: PoiCategory.hospital,
        location: LatLng(13.2355, 77.7110),
        isWellLitSafeStop: true,
      ),
      RidePoi(
        id: 'poi_mech',
        name: 'Highway Tyre & Puncture Care',
        category: PoiCategory.mechanic,
        location: LatLng(13.2510, 77.7090),
      ),
      RidePoi(
        id: 'poi_atm',
        name: 'SBI Highway ATM',
        category: PoiCategory.atm,
        location: LatLng(13.2280, 77.7130),
      ),
    ];
  }
}
