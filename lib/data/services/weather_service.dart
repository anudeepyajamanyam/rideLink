import 'dart:convert';
import 'package:http/http.dart' as http;
import 'quota_logger.dart';

class RideWeatherSummary {
  const RideWeatherSummary({
    required this.tempCelsius,
    required this.rainWarning,
    required this.sunsetTime,
    required this.fetchedAt,
    this.isUnavailable = false,
    this.isStale = false,
    this.isSample = false,
  });

  factory RideWeatherSummary.unavailable() => RideWeatherSummary(
        tempCelsius: 0,
        rainWarning: null,
        sunsetTime: '',
        fetchedAt: DateTime.now(),
        isUnavailable: true,
      );

  RideWeatherSummary copyWith({bool? isStale}) => RideWeatherSummary(
        tempCelsius: tempCelsius,
        rainWarning: rainWarning,
        sunsetTime: sunsetTime,
        fetchedAt: fetchedAt,
        isUnavailable: isUnavailable,
        isStale: isStale ?? this.isStale,
        isSample: isSample,
      );

  final double tempCelsius;
  final String? rainWarning;
  final String sunsetTime;
  final DateTime fetchedAt;
  final bool isUnavailable;
  final bool isStale;
  final bool isSample;

  String toBannerText({double? remainingKm}) {
    if (isUnavailable) return 'Weather unavailable';
    final parts = <String>[
      if (isSample) 'Sample',
      '${tempCelsius.round()}°C',
      ?rainWarning,
      if (sunsetTime.trim().isNotEmpty && remainingKm != null && remainingKm > 0)
        'Sunset $sunsetTime · ${remainingKm.round()} km to go'
      else if (sunsetTime.trim().isNotEmpty)
        'Sunset $sunsetTime',
      if (isStale) 'Cached · may be outdated',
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
  final Map<String, RideWeatherSummary> _cache = {};

  static String _cacheKey(double lat, double lng) =>
      '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}';

  @override
  Future<RideWeatherSummary> fetchRouteWeather({
    required double lat,
    required double lng,
  }) async {
    final key = _cacheKey(lat, lng);
    final existing = _cache[key];
    if (existing != null &&
        DateTime.now().difference(existing.fetchedAt).inMinutes < 30) {
      return existing;
    }

    if (QuotaLogger.instance.isNearLimit('openMeteo')) {
      return existing?.copyWith(isStale: true) ?? RideWeatherSummary.unavailable();
    }
    QuotaLogger.instance.recordCall('openMeteo');

    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lng'
        '&current=temperature_2m,precipitation&daily=sunset&timezone=auto&forecast_days=1',
      );
      final resp = await _client.get(uri);
      if (resp.statusCode != 200) {
        return existing?.copyWith(isStale: true) ?? RideWeatherSummary.unavailable();
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final rawTemp = (data['current']?['temperature_2m'] as num?)?.toDouble();
      if (rawTemp == null) {
        return existing?.copyWith(isStale: true) ?? RideWeatherSummary.unavailable();
      }
      final rawPrecip =
          (data['current']?['precipitation'] as num?)?.toDouble();
      final sunsetList = data['daily']?['sunset'] as List? ?? const [];
      var sunset = '';
      if (sunsetList.isNotEmpty) {
        final iso = sunsetList.first.toString();
        final tIdx = iso.indexOf('T');
        if (tIdx != -1 && iso.length >= tIdx + 6) {
          sunset = iso.substring(tIdx + 1, tIdx + 6);
        }
      }

      final summary = RideWeatherSummary(
        tempCelsius: rawTemp,
        rainWarning: rawPrecip == null
            ? 'Precipitation unknown'
            : (rawPrecip > 0.2 ? 'Rain at this location' : null),
        sunsetTime: sunset,
        fetchedAt: DateTime.now(),
      );
      _cache[key] = summary;
      return summary;
    } catch (_) {
      return existing?.copyWith(isStale: true) ?? RideWeatherSummary.unavailable();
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
      isSample: true,
    );
  }
}
