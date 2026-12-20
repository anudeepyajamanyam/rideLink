import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// Debug-builds-only live telemetry & reliability diagnostics screen.
/// Displays GPS interval, VAD level, current bitrate, TURN vs direct ICE,
/// foreground service status, pending alarms, and a simulated crash trigger.
class RideDiagnosticsScreen extends StatelessWidget {
  const RideDiagnosticsScreen({
    super.key,
    required this.gpsIntervalSeconds,
    required this.vadLevel,
    required this.bitrateKbps,
    required this.usingTurnRelay,
    required this.foregroundServiceActive,
    required this.pendingCheckInAlarm,
    this.onSimulateCrash,
  });

  final int gpsIntervalSeconds;
  final double vadLevel;
  final int bitrateKbps;
  final bool usingTurnRelay;
  final bool foregroundServiceActive;
  final String pendingCheckInAlarm;
  final VoidCallback? onSimulateCrash;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const Scaffold(
        body: Center(child: Text('Available in debug builds only.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ride Diagnostics (Debug)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MetricTile(
            label: 'GPS Update Interval',
            value: '${gpsIntervalSeconds}s (adaptive 5–9s while moving)',
          ),
          _MetricTile(
            label: 'VAD Audio Level',
            value: vadLevel.toStringAsFixed(3),
          ),
          _MetricTile(
            label: 'Voice Bitrate Cap',
            value: '$bitrateKbps kbps',
          ),
          _MetricTile(
            label: 'ICE Connection Path',
            value: usingTurnRelay ? 'TURN Relay' : 'Direct P2P / STUN',
          ),
          _MetricTile(
            label: 'Foreground Service',
            value: foregroundServiceActive ? 'ACTIVE' : 'STOPPED',
          ),
          _MetricTile(
            label: 'Pending Check-In Alarm',
            value: pendingCheckInAlarm,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AlongsideTheme.emergencyRed,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: onSimulateCrash,
            icon: const Icon(Icons.warning_amber_rounded),
            label: const Text('Simulate Crash Trigger (20s Countdown)'),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(value),
      ),
    );
  }
}
