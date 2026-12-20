import 'dart:convert';

class RideSummary {
  const RideSummary({
    required this.id,
    required this.rideName,
    required this.startedAt,
    required this.endedAt,
    required this.distanceKm,
    required this.movingTime,
    required this.stopCount,
    required this.maxSpeedKmh,
    this.routeLabel = '',
  });

  final String id;
  final String rideName;
  final DateTime startedAt;
  final DateTime endedAt;
  final double distanceKm;
  final Duration movingTime;
  final int stopCount;
  final double maxSpeedKmh;
  final String routeLabel;

  double get avgSpeedKmh {
    final hours = movingTime.inSeconds / 3600.0;
    if (hours <= 0) return 0;
    return distanceKm / hours;
  }

  String toShareableCardText() {
    final mins = movingTime.inMinutes;
    final h = mins ~/ 60;
    final m = mins % 60;
    return 'Alongside Summary · $rideName\n'
        'Distance: ${distanceKm.toStringAsFixed(1)} km\n'
        'Moving time: ${h}h ${m}m | Stops: $stopCount\n'
        'Max speed: ${maxSpeedKmh.round()} km/h | Avg: ${avgSpeedKmh.round()} km/h'
        '${routeLabel.isNotEmpty ? '\nRoute: $routeLabel' : ''}';
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'rideName': rideName,
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt.toIso8601String(),
        'distanceKm': distanceKm,
        'movingSeconds': movingTime.inSeconds,
        'stopCount': stopCount,
        'maxSpeedKmh': maxSpeedKmh,
        'routeLabel': routeLabel,
      };

  factory RideSummary.fromMap(Map<String, dynamic> map) {
    return RideSummary(
      id: map['id'] as String? ?? '',
      rideName: map['rideName'] as String? ?? 'Group Ride',
      startedAt:
          DateTime.tryParse(map['startedAt']?.toString() ?? '') ?? DateTime.now(),
      endedAt:
          DateTime.tryParse(map['endedAt']?.toString() ?? '') ?? DateTime.now(),
      distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 0,
      movingTime: Duration(seconds: (map['movingSeconds'] as num?)?.toInt() ?? 0),
      stopCount: (map['stopCount'] as num?)?.toInt() ?? 0,
      maxSpeedKmh: (map['maxSpeedKmh'] as num?)?.toDouble() ?? 0,
      routeLabel: map['routeLabel'] as String? ?? '',
    );
  }

  String toJsonString() => jsonEncode(toMap());
  factory RideSummary.fromJsonString(String raw) =>
      RideSummary.fromMap(Map<String, dynamic>.from(jsonDecode(raw) as Map));
}
