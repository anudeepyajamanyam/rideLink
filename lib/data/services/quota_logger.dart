import 'package:flutter/foundation.dart';

/// Logs daily API usage per external service so quota exhaustion is noticed
/// early and services can degrade gracefully to cached/demo data.
class QuotaLogger {
  QuotaLogger._();
  static final QuotaLogger instance = QuotaLogger._();

  final Map<String, int> _dailyCounts = {};
  final Map<String, int> _dailyLimits = const {
    'openRouteService_directions': 2000,
    'openRouteService_geocode': 3000,
    'openMeteo': 10000,
    'overpassCache': 500,
    'nominatim': 100,
  };

  void recordCall(String serviceKey) {
    final next = (_dailyCounts[serviceKey] ?? 0) + 1;
    _dailyCounts[serviceKey] = next;
    final limit = _dailyLimits[serviceKey];
    if (limit != null && next >= (limit * 0.85).round()) {
      debugPrint(
        '[QuotaLogger] WARNING: $serviceKey at $next/$limit daily requests',
      );
    }
  }

  int countFor(String serviceKey) => _dailyCounts[serviceKey] ?? 0;

  bool isNearLimit(String serviceKey) {
    final limit = _dailyLimits[serviceKey];
    if (limit == null) return false;
    return countFor(serviceKey) >= (limit * 0.9).round();
  }

  Map<String, int> snapshot() => Map.unmodifiable(_dailyCounts);

  void reset() => _dailyCounts.clear();
}
