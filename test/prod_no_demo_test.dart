import 'package:flutter_test/flutter_test.dart';
import 'package:ridelink/core/config/app_config.dart';
import 'package:ridelink/data/services/emergency_card_repository.dart';
import 'package:ridelink/data/services/garage_repository.dart';
import 'package:ridelink/data/services/offline_map_service.dart';
import 'package:ridelink/data/services/poi_service.dart';
import 'package:ridelink/data/services/routing_service.dart';
import 'package:ridelink/data/services/sos_service.dart';
import 'package:ridelink/data/services/weather_service.dart';

void main() {
  test('prod and sideload flavors NEVER resolve Demo* service implementations',
      () {
    for (final flavor in [AppFlavor.prod, AppFlavor.sideload]) {
      final cfg = AppConfig(
        flavor: flavor,
        locationWsUrl: '',
        tripShareBaseUrl: '',
        offlineMapsBaseUrl: '',
        turnServerUrl: '',
        liveKitUrl: '',
        tokenWorkerBaseUrl: '',
        openRouteServiceApiKey: '',
        rtdbDatabaseUrl: '',
      );
      expect(cfg.useDemo, isFalse);

      final sos = cfg.useDemo
          ? DemoSosService()
          : AndroidSosService(allowNativeSms: cfg.allowNativeSms);
      final emergencyCard = cfg.useDemo
          ? InMemoryEmergencyCardRepository()
          : EncryptedEmergencyCardRepository();
      final routing = cfg.useDemo
          ? DemoRoutingService()
          : OpenRouteServiceRouting(apiKey: cfg.openRouteServiceApiKey);
      final offlineMaps = cfg.useDemo
          ? DemoOfflineMapService()
          : R2OfflineMapService(baseR2Url: cfg.offlineMapsBaseUrl);
      final poi = cfg.useDemo
          ? DemoPoiService()
          : CachedOverpassPoiService(cacheBaseUrl: '');
      final weather = cfg.useDemo
          ? DemoWeatherService()
          : OpenMeteoWeatherService();
      final garage = cfg.useDemo
          ? DemoGarageRepository()
          : EncryptedGarageRepository();

      expect(sos, isNot(isA<DemoSosService>()));
      expect(emergencyCard, isNot(isA<InMemoryEmergencyCardRepository>()));
      expect(routing, isNot(isA<DemoRoutingService>()));
      expect(offlineMaps, isNot(isA<DemoOfflineMapService>()));
      expect(poi, isNot(isA<DemoPoiService>()));
      expect(weather, isNot(isA<DemoWeatherService>()));
      expect(garage, isNot(isA<DemoGarageRepository>()));
    }
  });
}
