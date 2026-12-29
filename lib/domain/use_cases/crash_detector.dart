import 'dart:math' as math;

class ImuSample {
  const ImuSample({
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
    required this.timestamp,
  });

  /// Accelerometer in m/s^2
  final double ax;
  final double ay;
  final double az;

  /// Gyroscope in rad/s
  final double gx;
  final double gy;
  final double gz;

  final DateTime timestamp;

  double get accelMagnitude => math.sqrt(ax * ax + ay * ay + az * az);
  double get gyroMagnitude => math.sqrt(gx * gx + gy * gy + gz * gz);
}

class CrashThresholds {
  const CrashThresholds({
    this.impactAccelMs2 = 34.0, // ~3.5g impact spike
    this.rotationSpikeRadS = 4.5, // sudden tumble/lean
    this.stillnessBandLowMs2 = 8.2,
    this.stillnessBandHighMs2 = 11.4,
    this.stillnessWindow = const Duration(seconds: 3),
    this.requireSpeedDrop = true,
    this.minSpeedBeforeKmh = 20.0,
    this.maxSpeedAfterKmh = 8.0,
  });

  final double impactAccelMs2;
  final double rotationSpikeRadS;
  final double stillnessBandLowMs2;
  final double stillnessBandHighMs2;
  final Duration stillnessWindow;
  final bool requireSpeedDrop;
  final double minSpeedBeforeKmh;
  final double maxSpeedAfterKmh;
}

/// Pure, deterministic crash/fall detector testable with simulated IMU streams.
///
/// Detection pipeline:
/// 1. High-G impact spike (> [CrashThresholds.impactAccelMs2]) OR combined
///    moderate impact + high angular velocity (> [CrashThresholds.rotationSpikeRadS]).
/// 2. Post-impact stillness window (~3s near 1g gravity) to filter out
///    potholes or phone drops while riding.
class CrashDetector {
  CrashDetector({this.thresholds = const CrashThresholds()});

  final CrashThresholds thresholds;

  DateTime? _impactDetectedAt;
  DateTime? _stillSince;
  bool _triggered = false;
  double? _speedBeforeImpactKmh;
  double? _latestSpeedKmh;

  bool get isImpactPending => _impactDetectedAt != null && !_triggered;

  /// Feed latest GPS speed in km/h so potholes or dropped phones at rest
  /// don't trigger false crash alerts.
  void updateGpsSpeed(double speedKmh) {
    _latestSpeedKmh = speedKmh;
  }

  void reset() {
    _impactDetectedAt = null;
    _stillSince = null;
    _triggered = false;
    _speedBeforeImpactKmh = null;
  }

  /// Processes a single IMU sample. Returns `true` once when a crash is confirmed
  /// and the 20-second "Are you OK?" countdown should begin.
  bool processSample(ImuSample sample, {double? speedKmh}) {
    if (speedKmh != null) {
      _latestSpeedKmh = speedKmh;
    }
    if (_triggered) return false;

    final accel = sample.accelMagnitude;
    final gyro = sample.gyroMagnitude;

    final severeImpact = accel >= thresholds.impactAccelMs2;
    final tumbleImpact = accel >= (thresholds.impactAccelMs2 * 0.72) &&
        gyro >= thresholds.rotationSpikeRadS;

    if (severeImpact || tumbleImpact) {
      _impactDetectedAt = sample.timestamp;
      _speedBeforeImpactKmh = _latestSpeedKmh;
      _stillSince = null;
      return false;
    }

    final impactAt = _impactDetectedAt;
    if (impactAt == null) return false;

    // Expire pending impact if rider kept moving normally for > 15s
    if (sample.timestamp.difference(impactAt) > const Duration(seconds: 15)) {
      reset();
      return false;
    }

    final isStill = accel >= thresholds.stillnessBandLowMs2 &&
        accel <= thresholds.stillnessBandHighMs2 &&
        gyro < 1.2;

    if (isStill) {
      _stillSince ??= sample.timestamp;
      if (sample.timestamp.difference(_stillSince!) >= thresholds.stillnessWindow) {
        if (thresholds.requireSpeedDrop) {
          final before = _speedBeforeImpactKmh;
          final after = _latestSpeedKmh;
          final confirmedDrop = before != null &&
              after != null &&
              before >= thresholds.minSpeedBeforeKmh &&
              after <= thresholds.maxSpeedAfterKmh;
          if (!confirmedDrop) {
            // Reset false alarm (e.g., phone dropped while parked or pothole while riding on).
            reset();
            return false;
          }
        }
        _triggered = true;
        return true;
      }
    } else {
      _stillSince = null;
    }

    return false;
  }
}
