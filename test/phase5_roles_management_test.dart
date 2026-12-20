import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/domain/models/ride_summary.dart';
import 'package:alongside/domain/models/rider.dart';
import 'package:alongside/domain/use_cases/ride_reminder_engine.dart';
import 'package:alongside/domain/use_cases/ride_role_policy.dart';

void main() {
  group('Phase 5 roles, reminders & ride summary', () {
    const lead = Rider(
      uid: 'u1',
      displayName: 'Lead Rider',
      bikeName: 'Himalayan 450',
      intercomBrand: 'Cardo',
      lat: 12.9,
      lng: 77.6,
      speedKmh: 60,
      heading: 0,
      isConnected: true,
      isSpeaking: false,
      isMuted: true,
      role: RiderRole.lead,
    );
    const member = Rider(
      uid: 'u2',
      displayName: 'Pack Rider',
      bikeName: 'Duke 390',
      intercomBrand: 'Sena',
      lat: 12.9,
      lng: 77.6,
      speedKmh: 60,
      heading: 0,
      isConnected: true,
      isSpeaking: false,
      isMuted: true,
      role: RiderRole.member,
    );

    test('RideRolePolicy enforces leader-only actions and handover', () {
      expect(RideRolePolicy.canPerform(RiderRole.lead, RideAction.endRide), isTrue);
      expect(RideRolePolicy.canPerform(RiderRole.member, RideAction.endRide), isFalse);
      expect(RideRolePolicy.canPerform(RiderRole.sweep, RideAction.priorityTalk), isFalse);
      expect(RideRolePolicy.canPerform(RiderRole.member, RideAction.dropPin), isTrue);

      final handedOver = RideRolePolicy.handoverLeader(
        members: [lead, member],
        currentLeader: lead,
        targetUid: 'u2',
      );
      expect(handedOver.firstWhere((r) => r.uid == 'u1').role, RiderRole.member);
      expect(handedOver.firstWhere((r) => r.uid == 'u2').role, RiderRole.lead);

      expect(
        () => RideRolePolicy.handoverLeader(
          members: [lead, member],
          currentLeader: member,
          targetUid: 'u1',
        ),
        throwsStateError,
      );
    });

    test('RideReminderEngine triggers fuel and rest alerts at configured intervals',
        () {
      final engine = RideReminderEngine(
        fuelIntervalKm: 200,
        restIntervalKm: 120,
        restIntervalTime: const Duration(minutes: 90),
      );

      expect(
        engine.evaluate(
          totalDistanceKm: 80,
          movingTime: const Duration(minutes: 60),
        ),
        isEmpty,
      );

      final restOnly = engine.evaluate(
        totalDistanceKm: 125,
        movingTime: const Duration(minutes: 95),
      );
      expect(restOnly.length, 1);
      expect(restOnly.first.kind, RideReminderKind.rest);

      final fuel = engine.evaluate(
        totalDistanceKm: 210,
        movingTime: const Duration(minutes: 150),
      );
      expect(fuel.any((r) => r.kind == RideReminderKind.fuel), isTrue);
    });

    test('RideSummary round-trips JSON and builds shareable ride card text', () {
      final summary = RideSummary(
        id: 'sum_1',
        rideName: 'Nandi Hills Dawn Run',
        startedAt: DateTime(2026, 5, 10, 5, 30),
        endedAt: DateTime(2026, 5, 10, 9, 0),
        distanceKm: 132.5,
        movingTime: const Duration(hours: 2, minutes: 30),
        stopCount: 2,
        maxSpeedKmh: 108,
        routeLabel: 'Bengaluru → Nandi Hills',
      );

      final decoded = RideSummary.fromJsonString(summary.toJsonString());
      expect(decoded.distanceKm, 132.5);
      expect(decoded.avgSpeedKmh, closeTo(53.0, 0.1));
      expect(decoded.toShareableCardText(), contains('Nandi Hills Dawn Run'));
    });
  });
}
