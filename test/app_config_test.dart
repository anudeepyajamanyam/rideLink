import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('parseFlavor defaults to prod and recognizes demo and sideload', () {
      expect(AppConfig.parseFlavor('demo'), AppFlavor.demo);
      expect(AppConfig.parseFlavor('sideload'), AppFlavor.sideload);
      expect(AppConfig.parseFlavor('prod'), AppFlavor.prod);
      expect(AppConfig.parseFlavor('playstore'), AppFlavor.prod);
      expect(AppConfig.parseFlavor('unknown'), AppFlavor.prod);
    });

    test('demo enables useDemo and disables native SMS', () {
      final cfg = AppConfig.demo();
      expect(cfg.useDemo, isTrue);
      expect(cfg.allowNativeSms, isFalse);
      expect(cfg.enableLiveKit, isFalse);
      expect(cfg.hasTurnServer, isFalse);
      expect(cfg.hasLocationWs, isFalse);
      expect(cfg.hasTripShare, isFalse);
      expect(cfg.hasOfflineMapsHost, isFalse);
    });

    test('sideload allows native SMS while prod uses sms composer fallback', () {
      const prod = AppConfig(
        flavor: AppFlavor.prod,
        locationWsUrl: '',
        tripShareBaseUrl: '',
        offlineMapsBaseUrl: '',
        turnServerUrl: '',
        liveKitUrl: '',
        tokenWorkerBaseUrl: '',
        openRouteServiceApiKey: '',
        rtdbDatabaseUrl: '',
      );
      const sideload = AppConfig(
        flavor: AppFlavor.sideload,
        locationWsUrl: 'wss://loc.example.com',
        tripShareBaseUrl: 'https://share.example.com',
        offlineMapsBaseUrl: 'https://maps.example.com',
        turnServerUrl: 'turn:turn.example.com:3478',
        liveKitUrl: 'wss://lk.example.com',
        tokenWorkerBaseUrl: 'https://tok.example.com',
        openRouteServiceApiKey: 'key',
        rtdbDatabaseUrl: 'https://db.example.com',
        enableLiveKit: true,
      );
      expect(prod.useDemo, isFalse);
      expect(prod.allowNativeSms, isFalse);
      expect(prod.hasLiveKit, isFalse);
      expect(sideload.useDemo, isFalse);
      expect(sideload.allowNativeSms, isTrue);
      expect(sideload.hasTurnServer, isTrue);
      expect(sideload.hasLiveKit, isTrue);
      expect(sideload.hasTokenWorker, isTrue);
      expect(sideload.hasLocationWs, isTrue);
      expect(sideload.hasTripShare, isTrue);
      expect(sideload.hasOfflineMapsHost, isTrue);
      expect(sideload.hasOrsApiKey, isTrue);
      expect(sideload.hasRtdbUrl, isTrue);
    });
  });
}
