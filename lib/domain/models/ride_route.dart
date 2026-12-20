import 'dart:math' as math;
import 'package:gpx/gpx.dart';
import 'package:latlong2/latlong.dart';

class TurnStep {
  const TurnStep({
    required this.instruction,
    required this.distanceMeters,
    required this.location,
  });

  final String instruction;
  final double distanceMeters;
  final LatLng location;
}

class RegroupSuggestion {
  const RegroupSuggestion({
    required this.location,
    required this.reason,
    required this.distanceFromStartKm,
  });

  final LatLng location;
  final String reason;
  final double distanceFromStartKm;
}

class RideRoute {
  const RideRoute({
    required this.id,
    required this.name,
    required this.points,
    this.steps = const [],
    this.regroupPoints = const [],
    this.totalDistanceKm = 0,
    this.estimatedMinutes = 0,
  });

  final String id;
  final String name;
  final List<LatLng> points;
  final List<TurnStep> steps;
  final List<RegroupSuggestion> regroupPoints;
  final double totalDistanceKm;
  final int estimatedMinutes;

  /// Exports this route to standard GPX 1.1 XML.
  String toGpxString() {
    final gpx = Gpx();
    gpx.creator = 'Alongside';
    gpx.metadata = Metadata(name: name, time: DateTime.now());
    final trkseg = Trkseg(
      trkpts: points
          .map((p) => Wpt(lat: p.latitude, lon: p.longitude))
          .toList(),
    );
    gpx.trks = [Trk(name: name, trksegs: [trkseg])];
    return GpxWriter().asString(gpx, pretty: true);
  }

  /// Imports a GPX 1.1 string and auto-detects tricky hairpin/regroup points.
  static RideRoute fromGpxString(String xml, {String id = 'gpx_import'}) {
    final gpx = GpxReader().fromString(xml);
    final pts = <LatLng>[];
    for (final trk in gpx.trks) {
      for (final seg in trk.trksegs) {
        for (final wpt in seg.trkpts) {
          if (wpt.lat != null && wpt.lon != null) {
            pts.add(LatLng(wpt.lat!, wpt.lon!));
          }
        }
      }
    }
    if (pts.isEmpty) {
      for (final rte in gpx.rtes) {
        for (final wpt in rte.rtepts) {
          if (wpt.lat != null && wpt.lon != null) {
            pts.add(LatLng(wpt.lat!, wpt.lon!));
          }
        }
      }
    }

    final distKm = computeTotalKm(pts);
    return RideRoute(
      id: id,
      name: gpx.metadata?.name ?? 'Imported GPX Route',
      points: pts,
      regroupPoints: detectTrickyRegroupPoints(pts),
      totalDistanceKm: distKm,
      estimatedMinutes: (distKm / 45.0 * 60).round(),
    );
  }

  static double computeTotalKm(List<LatLng> pts) {
    if (pts.length < 2) return 0;
    const d = Distance();
    var sum = 0.0;
    for (var i = 1; i < pts.length; i++) {
      sum += d.as(LengthUnit.Kilometer, pts[i - 1], pts[i]);
    }
    return sum;
  }

  /// Detects sharp turns (>= 55 deg heading change) and suggests regroup points
  /// slightly before the tricky section.
  static List<RegroupSuggestion> detectTrickyRegroupPoints(List<LatLng> pts) {
    if (pts.length < 3) return const [];
    const d = Distance();
    final suggestions = <RegroupSuggestion>[];
    var cumulativeKm = 0.0;

    for (var i = 1; i < pts.length - 1; i++) {
      cumulativeKm += d.as(LengthUnit.Kilometer, pts[i - 1], pts[i]);
      final b1 = _bearing(pts[i - 1], pts[i]);
      final b2 = _bearing(pts[i], pts[i + 1]);
      var delta = (b2 - b1).abs();
      if (delta > 180) delta = 360 - delta;

      if (delta >= 55) {
        suggestions.add(
          RegroupSuggestion(
            location: pts[i],
            reason: 'Regroup before sharp turn (${delta.round()}°)',
            distanceFromStartKm: cumulativeKm,
          ),
        );
      }
    }
    return suggestions;
  }

  static double _bearing(LatLng a, LatLng b) {
    final lat1 = a.latitude * math.pi / 180;
    final lat2 = b.latitude * math.pi / 180;
    final dLon = (b.longitude - a.longitude) * math.pi / 180;
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }
}
