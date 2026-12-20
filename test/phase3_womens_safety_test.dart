import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/services/check_in_service.dart';
import 'package:alongside/data/services/safety_moderation_service.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/data/services/trip_share_service.dart';
import 'package:alongside/domain/models/emergency_card.dart';
import 'package:alongside/domain/use_cases/silent_sos_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('TripShareService', () {
    test('creates and stops auto-expiring trip share link', () async {
      final service = DemoTripShareService();
      final session = await service.startTripShare(
        riderName: 'Maya',
        lat: 13.19,
        lng: 77.70,
        batteryPercent: 91,
      );
      expect(session.isActive, isTrue);
      expect(session.shareUrl, contains('/t/'));

      await service.stopTripShare();
      expect(service.activeSession?.isActive, isFalse);
    });
  });

  group('CheckInService', () {
    test('escalates to silent SOS when deadline expires', () async {
      final sos = DemoSosService();
      final checkIn = CheckInService(sosService: sos);
      var escalatedCalled = false;

      checkIn.startCheckIn(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
        destinationLabel: 'Home',
        riderName: 'Maya',
        lat: 13.19,
        lng: 77.70,
        card: const EmergencyCard(
          contacts: [EmergencyContact(name: 'Dad', phone: '+919876543210')],
        ),
        onEscalated: (_) => escalatedCalled = true,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(escalatedCalled, isTrue);
      expect(sos.lastResult, isNotNull);
      checkIn.dispose();
    });
  });

  group('SilentSosDetector', () {
    test('triggers on 3 rapid shakes or 3 hardware button presses', () {
      final detector = SilentSosDetector();
      final t0 = DateTime(2026, 12, 19, 11, 0, 0);

      expect(detector.processAccel(26, 0, 0, t0), isFalse);
      expect(
        detector.processAccel(26, 0, 0, t0.add(const Duration(milliseconds: 400))),
        isFalse,
      );
      expect(
        detector.processAccel(26, 0, 0, t0.add(const Duration(milliseconds: 800))),
        isTrue,
      );

      expect(detector.processHardwareButtonPress(t0), isFalse);
      expect(
        detector.processHardwareButtonPress(t0.add(const Duration(milliseconds: 300))),
        isFalse,
      );
      expect(
        detector.processHardwareButtonPress(t0.add(const Duration(milliseconds: 600))),
        isTrue,
      );
    });
  });

  group('SafetyModerationService', () {
    test('block, report, buddy, and rate-limited unsafe flags', () {
      final mod = SafetyModerationService();
      mod.assignBuddy('rider_maya');
      expect(mod.buddyUid, 'rider_maya');

      mod.submitReport(
        reporterUid: 'rider_you',
        reportedUid: 'bad_actor',
        reason: 'Harassment',
      );
      expect(mod.blockedUids.contains('bad_actor'), isTrue);
      expect(mod.reports.length, 1);

      final t0 = DateTime(2026, 12, 19, 12, 0);
      expect(
        mod.flagUnsafeSpot(uid: 'rider_you', lat: 13.2, lng: 77.7, note: 'Unlit', now: t0),
        isTrue,
      );
      // Duplicate within 5 minutes is blocked (abuse protection)
      expect(
        mod.flagUnsafeSpot(
          uid: 'rider_you',
          lat: 13.2,
          lng: 77.7,
          note: 'Spam',
          now: t0.add(const Duration(minutes: 1)),
        ),
        isFalse,
      );
    });
  });
}
