import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/location_service.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/domain/models/emergency_card.dart';
import 'package:alongside/domain/models/rider.dart';
import 'package:alongside/domain/use_cases/crash_detector.dart';
import 'package:alongside/domain/use_cases/pack_monitor.dart';
import 'package:alongside/ui/features/tracking/view_models/tracking_view_model.dart';
import 'package:alongside/ui/features/tracking/views/tracking_view.dart';

void main() {
  group('CrashDetector', () {
    test('triggers after severe impact followed by 3s stillness', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 12, 19, 10, 0, 0);
      detector.updateGpsSpeed(45);

      // Normal riding (~9.8 m/s^2)
      expect(
        detector.processSample(
          ImuSample(ax: 0, ay: 0, az: 9.8, gx: 0.1, gy: 0, gz: 0, timestamp: t0),
        ),
        isFalse,
      );

      // Severe impact spike (~42 m/s^2)
      expect(
        detector.processSample(
          ImuSample(
            ax: 32,
            ay: 24,
            az: 12,
            gx: 5.0,
            gy: 2.0,
            gz: 1.0,
            timestamp: t0.add(const Duration(seconds: 1)),
          ),
        ),
        isFalse,
      );
      expect(detector.isImpactPending, isTrue);
      detector.updateGpsSpeed(0);

      // Rider lies still for 3 seconds
      expect(
        detector.processSample(
          ImuSample(
            ax: 0,
            ay: 9.8,
            az: 0,
            gx: 0.05,
            gy: 0,
            gz: 0,
            timestamp: t0.add(const Duration(seconds: 2)),
          ),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          ImuSample(
            ax: 0,
            ay: 9.8,
            az: 0,
            gx: 0.02,
            gy: 0,
            gz: 0,
            timestamp: t0.add(const Duration(seconds: 5)),
          ),
        ),
        isTrue,
      );
    });

    test('does not trigger on pothole when rider keeps moving', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 12, 19, 10, 0, 0);

      detector.processSample(
        ImuSample(ax: 35, ay: 0, az: 9.8, gx: 0.5, gy: 0, gz: 0, timestamp: t0),
      );
      // Stillness never lasts 3s; rider keeps vibrating/turning
      final confirmed = detector.processSample(
        ImuSample(
          ax: 4,
          ay: 2,
          az: 14.5,
          gx: 2.0,
          gy: 0,
          gz: 0,
          timestamp: t0.add(const Duration(seconds: 16)),
        ),
      );
      expect(confirmed, isFalse);
      expect(detector.isImpactPending, isFalse);
    });
  });

  group('PackMonitor', () {
    test('detects dropped behind rider and unexpected stop', () {
      final monitor = PackMonitor(
        config: const PackMonitorConfig(
          maxSeparationKm: 1.5,
          unexpectedStopDuration: Duration(minutes: 4),
        ),
      );
      final now = DateTime(2026, 12, 19, 10, 30);
      final members = [
        Rider(
          uid: 'lead',
          displayName: 'You',
          bikeName: 'Tiger 900',
          intercomBrand: 'Cardo',
          lat: 13.2000,
          lng: 77.7000,
          speedKmh: 70,
          role: RiderRole.lead,
          updatedAt: now,
        ),
        Rider(
          uid: 'sweep',
          displayName: 'Kabir',
          bikeName: 'F850GS',
          intercomBrand: 'FreedConn',
          lat: 13.1700, // ~3.3 km behind
          lng: 77.7000,
          speedKmh: 0,
          role: RiderRole.sweep,
          updatedAt: now.subtract(const Duration(minutes: 5)),
        ),
      ];

      final alerts = monitor.evaluate(members: members, now: now);
      expect(alerts.any((a) => a.type == PackAlertType.droppedBehind), isTrue);
      expect(alerts.any((a) => a.type == PackAlertType.unexpectedStop), isTrue);
    });
  });

  group('EmergencyCard', () {
    test('respects shareOnSos consent and round-trips JSON', () {
      const card = EmergencyCard(
        fullName: 'Ananya',
        bloodGroup: 'B+',
        allergies: 'Penicillin',
        contacts: [EmergencyContact(name: 'Mom', phone: '+919876543210')],
        shareOnSos: false,
      );
      expect(card.toSosSummary(), isEmpty);

      final consented = card.copyWith(shareOnSos: true);
      expect(consented.toSosSummary(), contains('B+'));
      expect(consented.toSosSummary(), contains('Penicillin'));

      final decoded = EmergencyCard.fromJsonString(consented.toJsonString());
      expect(decoded.bloodGroup, 'B+');
      expect(decoded.contacts.first.phone, '+919876543210');
    });
  });

  testWidgets('SOS does NOT trigger on an accidental single tap', (tester) async {
    final repo = LocalDemoRideRepository();
    final sos = DemoSosService();
    final vm = TrackingViewModel(
      rideRepository: repo,
      locationService: LocationService(),
      sosService: sos,
    );

    await tester.pumpWidget(
      MaterialApp(home: TrackingView(viewModel: vm)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Single tap SOS should NOT trigger
    await tester.tap(find.text('SOS'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(sos.lastResult, isNull);
    expect(vm.sosBanner, isNull);

    // Tapping 112 calls 112
    await tester.tap(find.text('112'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(sos.called112, isTrue);

    vm.dispose();
  });
}
