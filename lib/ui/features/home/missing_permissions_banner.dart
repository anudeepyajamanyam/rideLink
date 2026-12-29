import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme.dart';

/// Compact post-launch card that checks required Android permissions and lets
/// riders grant any missing ones individually without blocking the app.
class MissingPermissionsBanner extends StatefulWidget {
  const MissingPermissionsBanner({super.key});

  @override
  State<MissingPermissionsBanner> createState() =>
      _MissingPermissionsBannerState();
}

class _MissingPermissionsBannerState extends State<MissingPermissionsBanner>
    with WidgetsBindingObserver {
  bool _dismissed = false;
  bool _loaded = false;
  final Map<String, bool> _granted = {
    'location': true,
    'mic': true,
    'bluetooth': true,
    'notifications': true,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkStatuses();
    }
  }

  Future<void> _checkStatuses() async {
    try {
      final loc = await Permission.locationWhenInUse.status;
      final mic = await Permission.microphone.status;
      final bt = await Permission.bluetoothConnect.status;
      final notif = await Permission.notification.status;
      if (!mounted) return;
      setState(() {
        _granted['location'] = loc.isGranted;
        _granted['mic'] = mic.isGranted;
        _granted['bluetooth'] = bt.isGranted;
        _granted['notifications'] = notif.isGranted;
        _loaded = true;
      });
    } catch (_) {
      // Safe no-op in headless widget tests.
    }
  }

  Future<void> _request(String key) async {
    try {
      PermissionStatus status;
      switch (key) {
        case 'location':
          status = await Permission.locationWhenInUse.request();
          break;
        case 'mic':
          status = await Permission.microphone.request();
          break;
        case 'bluetooth':
          final statuses = await [
            Permission.bluetoothConnect,
            Permission.bluetoothScan,
          ].request();
          status = (statuses[Permission.bluetoothConnect]?.isGranted ?? false)
              ? PermissionStatus.granted
              : PermissionStatus.denied;
          break;
        default:
          status = await Permission.notification.request();
      }
      if (status.isPermanentlyDenied) {
        await openAppSettings();
      }
      await _checkStatuses();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _dismissed) return const SizedBox.shrink();
    final missing = _granted.entries.where((e) => !e.value).map((e) => e.key).toList();
    if (missing.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF231F18) : const Color(0xFFFFF4ED);
    final borderColor =
        isDark ? const Color(0xFF5A3B22) : const Color(0xFFF6C7A8);
    final textColor =
        isDark ? const Color(0xFFF3F1EA) : const Color(0xFF1A1512);

    const labels = {
      'location': ('Location', Icons.location_on_rounded),
      'mic': ('Microphone', Icons.mic_rounded),
      'bluetooth': ('Bluetooth', Icons.bluetooth_rounded),
      'notifications': ('Alerts', Icons.notifications_active_rounded),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.admin_panel_settings_outlined,
                color: Color(0xFFC2410C),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Enable permissions for live rides',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: textColor,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss permission reminder',
                onPressed: () => setState(() => _dismissed = true),
                icon: Icon(Icons.close_rounded, size: 18, color: textColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: missing.map((key) {
              final info = labels[key]!;
              return OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: isDark ? Colors.white : const Color(0xFF9A3412),
                  side: BorderSide(
                    color: isDark
                        ? AlongsideTheme.brandOrange
                        : const Color(0xFFC2410C),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _request(key),
                icon: Icon(info.$2, size: 18),
                label: Text('Allow ${info.$1}'),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
