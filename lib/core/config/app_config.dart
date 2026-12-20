import 'package:flutter/foundation.dart';

/// Build flavor controlling real vs demo services and SMS dispatch strategy.
enum AppFlavor {
  /// Local demo mode with mock data for zero-setup exploration.
  demo,

  /// Production build for Play Store distribution (uses sms: composer fallback only).
  prod,

  /// Production build for direct APK sideload (may use native SmsManager).
  sideload,
}

/// Centralized runtime configuration populated via `--dart-define`.
///
/// Never commit real keys or secrets. Copy `.env.example` to `.env` (gitignored)
/// and pass values via `--dart-define-from-file=.env` or individual
/// `--dart-define=KEY=VALUE` flags.
class AppConfig {
  const AppConfig({
    required this.flavor,
    required this.locationWsUrl,
    required this.tripShareBaseUrl,
    required this.offlineMapsBaseUrl,
    required this.turnServerUrl,
    required this.turnUsername,
    required this.turnCredential,
    required this.liveKitUrl,
    required this.tokenWorkerBaseUrl,
    required this.openRouteServiceApiKey,
    required this.rtdbDatabaseUrl,
    this.overpassEndpoint = 'https://overpass-api.de/api/interpreter',
    this.weatherEndpoint = 'https://api.open-meteo.com/v1/forecast',
    this.appDomain = 'ridelink.app',
  });

  final AppFlavor flavor;
  final String locationWsUrl;
  final String tripShareBaseUrl;
  final String offlineMapsBaseUrl;
  final String turnServerUrl;
  final String turnUsername;
  final String turnCredential;
  final String liveKitUrl;
  final String tokenWorkerBaseUrl;
  final String openRouteServiceApiKey;
  final String rtdbDatabaseUrl;
  final String overpassEndpoint;
  final String weatherEndpoint;
  final String appDomain;

  /// Demo implementations are allowed ONLY when explicitly running demo flavor.
  bool get useDemo => flavor == AppFlavor.demo;

  /// Native SMS (`SmsManager`) is restricted to sideload builds for Play Store compliance.
  bool get allowNativeSms => flavor == AppFlavor.sideload;

  bool get hasTurnServer => turnServerUrl.trim().isNotEmpty;
  bool get hasLiveKit => liveKitUrl.trim().isNotEmpty;
  bool get hasTokenWorker => tokenWorkerBaseUrl.trim().isNotEmpty;
  bool get hasLocationWs => locationWsUrl.trim().isNotEmpty;
  bool get hasTripShare => tripShareBaseUrl.trim().isNotEmpty;
  bool get hasOfflineMapsHost => offlineMapsBaseUrl.trim().isNotEmpty;
  bool get hasOrsApiKey => openRouteServiceApiKey.trim().isNotEmpty;
  bool get hasRtdbUrl => rtdbDatabaseUrl.trim().isNotEmpty;

  /// Reads configuration from compile-time `--dart-define` environment values.
  factory AppConfig.fromEnvironment() {
    const rawFlavor = String.fromEnvironment('APP_FLAVOR', defaultValue: 'prod');
    final flavor = parseFlavor(rawFlavor);

    return AppConfig(
      flavor: flavor,
      locationWsUrl: const String.fromEnvironment('LOCATION_WS_URL'),
      tripShareBaseUrl: const String.fromEnvironment('TRIP_SHARE_URL'),
      offlineMapsBaseUrl: const String.fromEnvironment('OFFLINE_MAPS_URL'),
      turnServerUrl: const String.fromEnvironment('TURN_SERVER_URL'),
      turnUsername: const String.fromEnvironment('TURN_USERNAME'),
      turnCredential: const String.fromEnvironment('TURN_CREDENTIAL'),
      liveKitUrl: const String.fromEnvironment('LIVEKIT_URL'),
      tokenWorkerBaseUrl: const String.fromEnvironment('TOKEN_WORKER_URL'),
      openRouteServiceApiKey: const String.fromEnvironment('ORS_API_KEY'),
      rtdbDatabaseUrl: const String.fromEnvironment('FIREBASE_RTDB_URL'),
      overpassEndpoint: const String.fromEnvironment(
        'OVERPASS_ENDPOINT',
        defaultValue: 'https://overpass-api.de/api/interpreter',
      ),
      weatherEndpoint: const String.fromEnvironment(
        'WEATHER_ENDPOINT',
        defaultValue: 'https://api.open-meteo.com/v1/forecast',
      ),
      appDomain: const String.fromEnvironment(
        'APP_DOMAIN',
        defaultValue: 'ridelink.app',
      ),
    );
  }

  /// Convenience demo config for tests and zero-setup previews.
  factory AppConfig.demo() => const AppConfig(
        flavor: AppFlavor.demo,
        locationWsUrl: '',
        tripShareBaseUrl: '',
        offlineMapsBaseUrl: '',
        turnServerUrl: '',
        turnUsername: '',
        turnCredential: '',
        liveKitUrl: '',
        tokenWorkerBaseUrl: '',
        openRouteServiceApiKey: '',
        rtdbDatabaseUrl: '',
      );

  static AppFlavor parseFlavor(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'demo':
        return AppFlavor.demo;
      case 'sideload':
        return AppFlavor.sideload;
      case 'prod':
      case 'playstore':
      case 'production':
      default:
        return AppFlavor.prod;
    }
  }

  @visibleForTesting
  Map<String, bool> get serviceAvailability => {
        'turn': hasTurnServer,
        'livekit': hasLiveKit,
        'tokenWorker': hasTokenWorker,
        'locationWs': hasLocationWs,
        'rtdb': hasRtdbUrl,
        'tripShare': hasTripShare,
        'offlineMaps': hasOfflineMapsHost,
        'ors': hasOrsApiKey,
      };
}
