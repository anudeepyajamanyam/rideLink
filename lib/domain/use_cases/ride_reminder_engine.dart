enum RideReminderKind {
  fuel('Fuel Stop Reminder'),
  rest('Rest Break Reminder');

  const RideReminderKind(this.label);
  final String label;
}

class RideReminder {
  const RideReminder({
    required this.kind,
    required this.message,
    required this.distanceKm,
    required this.elapsed,
  });

  final RideReminderKind kind;
  final String message;
  final double distanceKm;
  final Duration elapsed;
}

/// Evaluates ride distance & elapsed riding time to trigger timely fuel
/// and fatigue/rest break reminders without spamming the rider.
class RideReminderEngine {
  RideReminderEngine({
    this.fuelIntervalKm = 200.0,
    this.restIntervalKm = 120.0,
    this.restIntervalTime = const Duration(minutes: 90),
  });

  final double fuelIntervalKm;
  final double restIntervalKm;
  final Duration restIntervalTime;

  double _lastFuelAlertKm = 0.0;
  double _lastRestAlertKm = 0.0;
  Duration _lastRestAlertTime = Duration.zero;

  List<RideReminder> evaluate({
    required double totalDistanceKm,
    required Duration movingTime,
  }) {
    final alerts = <RideReminder>[];

    if (totalDistanceKm - _lastFuelAlertKm >= fuelIntervalKm) {
      _lastFuelAlertKm = totalDistanceKm;
      alerts.add(
        RideReminder(
          kind: RideReminderKind.fuel,
          message:
              'Covered ${totalDistanceKm.round()} km — consider a fuel stop soon.',
          distanceKm: totalDistanceKm,
          elapsed: movingTime,
        ),
      );
    }

    final dueRestByKm = (totalDistanceKm - _lastRestAlertKm) >= restIntervalKm;
    final dueRestByTime = (movingTime - _lastRestAlertTime) >= restIntervalTime;
    if (dueRestByKm || dueRestByTime) {
      _lastRestAlertKm = totalDistanceKm;
      _lastRestAlertTime = movingTime;
      alerts.add(
        RideReminder(
          kind: RideReminderKind.rest,
          message:
              'Time for a quick stretch & water break (${movingTime.inMinutes} min, ${totalDistanceKm.round()} km).',
          distanceKm: totalDistanceKm,
          elapsed: movingTime,
        ),
      );
    }

    return alerts;
  }

  void reset() {
    _lastFuelAlertKm = 0.0;
    _lastRestAlertKm = 0.0;
    _lastRestAlertTime = Duration.zero;
  }
}
