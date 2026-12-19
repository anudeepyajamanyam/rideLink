import 'dart:convert';
import 'package:http/http.dart' as http;
import 'quota_logger.dart';

class RideWeatherSummary {
  const RideWeatherSummary({
    required this.tempCelsius,
    required this.rainWarning,
    required this.sunsetTime,
    required this.fetchedAt,
  });

  final double tempCelsius;
  final String? rainWarning;
  final String sunsetTime;
  final DateTime fetchedAt;

  String toBannerText({double? remainingKm}) {
    final parts = <String>[
      '${tempCelsius.round()}°C',
      ?rainWarning,
      if (remainingKm != null && remainingKm > 0)
        'Sunset $sunsetTime · ${remainingKm.round()} km to go'
      else
        'Sunset $sunsetTime',
    ];
    return parts.join(' · ');
  }
}

abstract class WeatherService {
  Future<RideWeatherSummary> fetchRouteWeather({
    required double lat,
    required double lng,
  });
}

/// Open-Meteo weather & daylight service with 30-min cache.
/// Note: Free tier is non-commercial only (CC BY 4.0); self-host AGPLv3 or
/// use commercial endpoint before commercial launch.
class OpenMeteoWeatherService implements WeatherService {
  OpenMeteoWeatherService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  RideWeatherSummary? _cached;

  @override
  Future<RideWeatherSummary> fetchRouteWeather({
    required double lat,
    required double lng,
  }) async {
    final existing = _cached;
    if (existing != null &&
        DateTime.now().difference(existing.fetchedAt).inMinutes < 30) {
      return existing;
    }

    if (QuotaLogger.instance.isNearLimit('openMeteo')) {
      return existing ?? await DemoWeatherService().fetchRouteWeather(lat: lat, lng: lng);
    }
    QuotaLogger.instance.recordCall('openMeteo');

    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lng'
        '&current=temperature_2m,precipitation&daily=sunset&timezone=auto&forecast_days=1',
      );
      final resp = await _client.get(uri);
      if (resp.statusCode != 200) {
        return existing ?? await DemoWeatherService().fetchRouteWeather(lat: lat, lng: lng);
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final temp =
          (data['current']?['temperature_2m'] as num?)?.toDouble() ?? 24.0;
      final precip =
          (data['current']?['precipitation'] as num?)?.toDouble() ?? 0.0;
      final sunsetList = data['daily']?['sunset'] as List? ?? const [];
      var sunset = '18:15';
      if (sunsetList.isNotEmpty) {
        final iso = sunsetList.first.toString();
        final tIdx = iso.indexOf('T');
        if (tIdx != -1 && iso.length >= tIdx + 6) {
          sunset = iso.substring(tIdx + 1, tIdx + 6);
        }
      }

      final summary = RideWeatherSummary(
        tempCelsius: temp,
        rainWarning: precip > 0.2 ? 'Rain detected ahead' : null,
        sunsetTime: sunset,
        fetchedAt: DateTime.now(),
      );
      _cached = summary;
      return summary;
    } catch (_) {
      return existing ?? await DemoWeatherService().fetchRouteWeather(lat: lat, lng: lng);
    }
  }
}

class DemoWeatherService implements WeatherService {
  @override
  Future<RideWeatherSummary> fetchRouteWeather({
    required double lat,
    required double lng,
  }) async {
    return RideWeatherSummary(
      tempCelsius: 23,
      rainWarning: 'Rain in 40 min',
      sunsetTime: '18:12',
      fetchedAt: DateTime.now(),
    );
  }
}
