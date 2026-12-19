import 'dart:math' as math;

/// Detects Silent SOS triggers via rapid phone shake (3+ peaks within 2.5s)
/// or hardware volume/power triple-press pattern without playing any loud alarm.
class SilentSosDetector {
  final List<DateTime> _shakeTimestamps = [];
  final List<DateTime> _buttonPressTimestamps = [];

  static const double _shakeThresholdMs2 = 24.0;
  static const Duration _window = Duration(milliseconds: 2500);

  bool processAccel(double ax, double ay, double az, DateTime timestamp) {
    final mag = math.sqrt(ax * ax + ay * ay + az * az);
    if (mag < _shakeThresholdMs2) return false;

    if (_shakeTimestamps.isNotEmpty &&
        timestamp.difference(_shakeTimestamps.last).inMilliseconds < 250) {
      return false; // debounce single shake
    }
    _shakeTimestamps.add(timestamp);
    _shakeTimestamps.removeWhere((t) => timestamp.difference(t) > _window);
    if (_shakeTimestamps.length >= 3) {
      _shakeTimestamps.clear();
      return true;
    }
    return false;
  }

  bool processHardwareButtonPress(DateTime timestamp) {
    _buttonPressTimestamps.add(timestamp);
    _buttonPressTimestamps.removeWhere((t) => timestamp.difference(t) > _window);
    if (_buttonPressTimestamps.length >= 3) {
      _buttonPressTimestamps.clear();
      return true;
    }
    return false;
  }
}
