import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/services/check_in_service.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/domain/models/emergency_card.dart';
import 'package:alongside/domain/use_cases/crash_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Phase 4 crash detector sample IMU traces', () {
    test('impact followed by 3s stillness triggers crash countdown', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 1, 1, 8, 0, 0);
      detector.updateGpsSpeed(48);

      // Severe 40 m/s^2 impact spike
      expect(
        detector.processSample(
          ImuSample(ax: 38, ay: 12, az: 0, gx: 5.0, gy: 0, gz: 0, timestamp: t0),
        ),
        isFalse,
      );
      expect(detector.isImpactPending, isTrue);
      detector.updateGpsSpeed(0);

      // Still at ~9.8 m/s^2 for > 3 seconds
      expect(
        detector.processSample(
          ImuSample(
            ax: 0,
            ay: 0,
            az: 9.8,
            gx: 0.05,
            gy: 0,
            gz: 0,
            timestamp: t0.add(const Duration(seconds: 1)),
          ),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          ImuSample(
            ax: 0,
            ay: 0,
            az: 9.8,
            gx: 0.02,
            gy: 0,
            gz: 0,
            timestamp: t0.add(const Duration(seconds: 4)),
          ),
        ),
        isTrue,
      );
    });

    test('pothole bump followed by continued riding does NOT trigger', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 1, 1, 8, 0, 0);

      detector.processSample(
        ImuSample(ax: 0, ay: 0, az: 36, gx: 1.2, gy: 0, gz: 0, timestamp: t0),
      );
      // Continued vibration / motion resets stillness timer
      final triggered = detector.processSample(
        ImuSample(
          ax: 4,
          ay: 6,
          az: 13.5,
          gx: 2.0,
          gy: 0,
          gz: 0,
          timestamp: t0.add(const Duration(seconds: 4)),
        ),
      );
      expect(triggered, isFalse);
    });

    test('phone drop below threshold does NOT trigger', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 1, 1, 8, 0, 0);

      detector.processSample(
        ImuSample(ax: 15, ay: 10, az: 9, gx: 2.0, gy: 0, gz: 0, timestamp: t0),
      );
      expect(detector.isImpactPending, isFalse);
    });

    test('still phone never triggers crash alert', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 1, 1, 8, 0, 0);
      for (var i = 0; i < 10; i++) {
        expect(
          detector.processSample(
            ImuSample(
              ax: 0,
              ay: 0,
              az: 9.8,
              gx: 0,
              gy: 0,
              gz: 0,
              timestamp: t0.add(Duration(seconds: i)),
            ),
          ),
          isFalse,
        );
      }
    });
  });

  group('Phase 4 CheckInService persistence', () {
    test('persists check-in across restart and clears on markArrivedSafe',
        () async {
      final store = InMemorySecureKvStore();
      final service = CheckInService(
        sosService: DemoSosService(),
        store: store,
      );

      final deadline = DateTime.now().add(const Duration(hours: 2));
      await service.startCheckIn(
        deadline: deadline,
        destinationLabel: 'Nandi Hills Viewpoint',
        riderName: 'Anudeep',
        lat: 13.37,
        lng: 77.68,
        card: const EmergencyCard(),
      );

      // Simulate restart with fresh service reading same encrypted store
      final restoredService = CheckInService(
        sosService: DemoSosService(),
        store: store,
      );
      final restored = await restoredService.restorePersistedState();
      expect(restored, isNotNull);
      expect(restored!.destinationLabel, 'Nandi Hills Viewpoint');
      expect(restored.isActive, isTrue);

      await restoredService.markArrivedSafe();
      expect(await restoredService.restorePersistedState(), isNull);
      service.dispose();
      restoredService.dispose();
    });
  });
}
