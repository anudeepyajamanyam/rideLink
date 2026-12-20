import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme.dart';
import '../onboarding/location_permission_flow.dart';

class PreflightStatus {
  const PreflightStatus({
    required this.firebaseConfigured,
    required this.turnCredentialFetchOk,
    required this.foregroundServiceRunning,
    required this.ignoringBatteryOptimizations,
    required this.micGranted,
    required this.locationGranted,
    required this.backgroundLocationGranted,
    required this.notificationsGranted,
  });

  final bool firebaseConfigured;
  final bool turnCredentialFetchOk;
  final bool foregroundServiceRunning;
  final bool ignoringBatteryOptimizations;
  final bool micGranted;
  final bool locationGranted;
  final bool backgroundLocationGranted;
  final bool notificationsGranted;
}

/// Startup self-check screen for debug & sideload builds.
/// Every failed check displays an actionable button to fix it.
class PreflightCheckScreen extends StatefulWidget {
  const PreflightCheckScreen({
    super.key,
    required this.firebaseConfigured,
    required this.checkTurnCredentials,
    required this.checkBatteryExemption,
    required this.requestBatteryExemption,
    required this.foregroundServiceRunning,
    required this.onStartForegroundService,
  });

  final bool firebaseConfigured;
  final Future<bool> Function() checkTurnCredentials;
  final Future<bool> Function() checkBatteryExemption;
  final Future<void> Function() requestBatteryExemption;
  final bool foregroundServiceRunning;
  final VoidCallback onStartForegroundService;

  @override
  State<PreflightCheckScreen> createState() => _PreflightCheckScreenState();
}

class _PreflightCheckScreenState extends State<PreflightCheckScreen> {
  PreflightStatus? _status;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final turnOk = await widget.checkTurnCredentials();
    final batteryOk = await widget.checkBatteryExemption();
    final mic = await Permission.microphone.isGranted;
    final loc = await Permission.locationWhenInUse.isGranted;
    final bgLoc = await Permission.locationAlways.isGranted;
    final notif = await Permission.notification.isGranted;

    if (!mounted) return;
    setState(() {
      _status = PreflightStatus(
        firebaseConfigured: widget.firebaseConfigured,
        turnCredentialFetchOk: turnOk,
        foregroundServiceRunning: widget.foregroundServiceRunning,
        ignoringBatteryOptimizations: batteryOk,
        micGranted: mic,
        locationGranted: loc,
        backgroundLocationGranted: bgLoc,
        notificationsGranted: notif,
      );
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pre-Flight Self-Check'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading || s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _CheckTile(
                  label: 'Firebase configured',
                  ok: s.firebaseConfigured,
                  fixLabel: 'Docs',
                  onFix: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Add android/app/google-services.json (docs/MANUAL_SETUP.md)'),
                    ),
                  ),
                ),
                _CheckTile(
                  label: 'TURN credential fetch (1h ephemeral)',
                  ok: s.turnCredentialFetchOk,
                  fixLabel: 'Retry',
                  onFix: _refresh,
                ),
                _CheckTile(
                  label: 'Microphone permission',
                  ok: s.micGranted,
                  fixLabel: 'Grant',
                  onFix: () async {
                    await Permission.microphone.request();
                    await _refresh();
                  },
                ),
                _CheckTile(
                  label: 'Location permission',
                  ok: s.locationGranted,
                  fixLabel: 'Grant',
                  onFix: () async {
                    await LocationPermissionFlow.requestTwoStepLocation(context);
                    await _refresh();
                  },
                ),
                _CheckTile(
                  label: 'Background location ("Allow all the time")',
                  ok: s.backgroundLocationGranted,
                  fixLabel: 'Enable',
                  onFix: () async {
                    await LocationPermissionFlow.requestTwoStepLocation(context);
                    await _refresh();
                  },
                ),
                _CheckTile(
                  label: 'Notifications permission',
                  ok: s.notificationsGranted,
                  fixLabel: 'Grant',
                  onFix: () async {
                    await LocationPermissionFlow.requestNotifications();
                    await _refresh();
                  },
                ),
                _CheckTile(
                  label: 'Battery-optimization exemption',
                  ok: s.ignoringBatteryOptimizations,
                  fixLabel: 'Exempt',
                  onFix: () async {
                    await widget.requestBatteryExemption();
                    await _refresh();
                  },
                ),
                _CheckTile(
                  label: 'Foreground ride service running',
                  ok: s.foregroundServiceRunning,
                  fixLabel: 'Start',
                  onFix: () {
                    widget.onStartForegroundService();
                    _refresh();
                  },
                ),
              ],
            ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({
    required this.label,
    required this.ok,
    required this.fixLabel,
    required this.onFix,
  });

  final String label;
  final bool ok;
  final String fixLabel;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(
          ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color: ok ? AlongsideTheme.successGreen : AlongsideTheme.emergencyRed,
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(ok ? 'OK' : 'Action needed'),
        trailing: ok
            ? null
            : TextButton(
                onPressed: onFix,
                child: Text(fixLabel),
              ),
      ),
    );
  }
}
