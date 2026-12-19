import 'package:latlong2/latlong.dart';
import '../models/rider.dart';

enum PackAlertType {
  droppedBehind('Dropped Behind'),
  unexpectedStop('Unexpected Stop'),
  signalLost('Signal Lost');

  const PackAlertType(this.label);
  final String label;
}

class PackAlert {
  const PackAlert({
    required this.riderUid,
    required this.riderName,
    required this.type,
    required this.distanceKm,
    required this.message,
  });

  final String riderUid;
  final String riderName;
  final PackAlertType type;
  final double distanceKm;
  final String message;
}

class PackMonitorConfig {
  const PackMonitorConfig({
    this.maxSeparationKm = 1.5,
    this.unexpectedStopDuration = const Duration(minutes: 4),
    this.signalLostDuration = const Duration(minutes: 3),
  });

  final double maxSeparationKm;
  final Duration unexpectedStopDuration;
  final Duration signalLostDuration;
}

/// Evaluates pack cohesion and generates alerts for Lead and Sweep riders.
class PackMonitor {
  PackMonitor({this.config = const PackMonitorConfig()});

  final PackMonitorConfig config;
  final Distance _distance = const Distance();

  List<PackAlert> evaluate({
    required List<Rider> members,
    DateTime? now,
  }) {
    if (members.length < 2) return const [];
    final refTime = now ?? DateTime.now();

    final lead = members.where((m) => m.role == RiderRole.lead).firstOrNull ??
        members.first;

    final alerts = <PackAlert>[];
    for (final rider in members) {
      if (rider.uid == lead.uid) continue;

      final distKm = _distance.as(
        LengthUnit.Kilometer,
        LatLng(lead.lat, lead.lng),
        LatLng(rider.lat, rider.lng),
      );

      if (distKm > config.maxSeparationKm) {
        alerts.add(
          PackAlert(
            riderUid: rider.uid,
            riderName: rider.displayName,
            type: PackAlertType.droppedBehind,
            distanceKm: distKm,
            message:
                '${rider.displayName} is ${distKm.toStringAsFixed(1)} km behind ${lead.displayName}',
          ),
        );
      }

      final updatedAt = rider.updatedAt;
      if (updatedAt != null) {
        final age = refTime.difference(updatedAt);
        if (age >= config.signalLostDuration && !rider.isConnected) {
          alerts.add(
            PackAlert(
              riderUid: rider.uid,
              riderName: rider.displayName,
              type: PackAlertType.signalLost,
              distanceKm: distKm,
              message:
                  '${rider.displayName} lost signal ${age.inMinutes}m ago',
            ),
          );
        } else if (!rider.isMoving &&
            lead.isMoving &&
            age >= config.unexpectedStopDuration) {
          alerts.add(
            PackAlert(
              riderUid: rider.uid,
              riderName: rider.displayName,
              type: PackAlertType.unexpectedStop,
              distanceKm: distKm,
              message: '${rider.displayName} stopped moving unexpectedly',
            ),
          );
        }
      }
    }
    return alerts;
  }
}
