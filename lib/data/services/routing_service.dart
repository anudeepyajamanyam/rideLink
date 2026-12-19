import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../domain/models/ride_route.dart';
import 'quota_logger.dart';

abstract class RoutingService {
  Future<RideRoute?> computeRoute({
    required LatLng origin,
    required LatLng destination,
    String routeName = 'Group Route',
  });
}

/// OpenRouteService free-tier routing (2,000 Directions/day).
/// Behind [RoutingService] so self-hosted Valhalla or GraphHopper can replace it.
class OpenRouteServiceRouting implements RoutingService {
  OpenRouteServiceRouting({
    required this.apiKey,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  @override
  Future<RideRoute?> computeRoute({
    required LatLng origin,
    required LatLng destination,
    String routeName = 'Group Route',
  }) async {
    if (apiKey.isEmpty ||
        QuotaLogger.instance.isNearLimit('openRouteService_directions')) {
      return null;
    }

    QuotaLogger.instance.recordCall('openRouteService_directions');
    final uri = Uri.parse(
      'https://api.openrouteservice.org/v2/directions/driving-car/geojson',
    );
    try {
      final resp = await _client.post(
        uri,
        headers: {
          'Authorization': apiKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'coordinates': [
            [origin.longitude, origin.latitude],
            [destination.longitude, destination.latitude],
          ],
        }),
      );
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final features = data['features'] as List? ?? const [];
      if (features.isEmpty) return null;

      final feature = features.first as Map<String, dynamic>;
      final coords =
          (feature['geometry']?['coordinates'] as List? ?? const []);
      final pts = coords
          .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
          .toList();

      final summary =
          feature['properties']?['summary'] as Map<String, dynamic>? ?? const {};
      final distKm = ((summary['distance'] as num?)?.toDouble() ?? 0) / 1000.0;
      final durMin =
          (((summary['duration'] as num?)?.toDouble() ?? 0) / 60.0).round();

      return RideRoute(
        id: 'ors_${DateTime.now().millisecondsSinceEpoch}',
        name: routeName,
        points: pts,
        regroupPoints: RideRoute.detectTrickyRegroupPoints(pts),
        totalDistanceKm: distKm,
        estimatedMinutes: durMin,
      );
    } catch (_) {
      return null;
    }
  }
}

class DemoRoutingService implements RoutingService {
  @override
  Future<RideRoute?> computeRoute({
    required LatLng origin,
    required LatLng destination,
    String routeName = 'Nandi Hills Twisties',
  }) async {
    const pts = [
      LatLng(13.1986, 77.7066),
      LatLng(13.2410, 77.7080),
      LatLng(13.2920, 77.7010),
      LatLng(13.3420, 77.6840),
      LatLng(13.3702, 77.6835),
    ];
    return RideRoute(
      id: 'demo_nandi_route',
      name: routeName,
      points: pts,
      steps: const [
        TurnStep(
          instruction: 'Head north on NH 44 toward Devanahalli',
          distanceMeters: 12400,
          location: LatLng(13.1986, 77.7066),
        ),
        TurnStep(
          instruction: 'Turn left toward Nandi Hills Ghat climb',
          distanceMeters: 8200,
          location: LatLng(13.2920, 77.7010),
        ),
      ],
      regroupPoints: RideRoute.detectTrickyRegroupPoints(pts),
      totalDistanceKm: 24.6,
      estimatedMinutes: 38,
    );
  }
}
