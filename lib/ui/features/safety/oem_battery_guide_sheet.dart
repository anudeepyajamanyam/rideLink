import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme.dart';

/// Guides riders on aggressive Android OEMs (OnePlus, Xiaomi, Samsung, Vivo)
/// to disable background killing so GPS, check-ins, and crash detection keep
/// working when the screen is off inside a jacket pocket.
class OemBatteryGuideSheet extends StatelessWidget {
  const OemBatteryGuideSheet({super.key});

  static const _guides = [
    (
      brand: 'OnePlus (OxygenOS)',
      steps:
          'Settings → Apps → Alongside → Battery Usage → Allow background activity & Allow auto-launch. Lock Alongside in Recents.',
    ),
    (
      brand: 'Xiaomi / Redmi / POCO (MIUI / HyperOS)',
      steps:
          'Settings → Apps → Manage Apps → Alongside → Enable Autostart, set Battery Saver to "No restrictions", and lock in Recents.',
    ),
    (
      brand: 'Samsung (One UI)',
      steps:
          'Settings → Apps → Alongside → Battery → Select "Unrestricted". Remove from "Sleeping / Deep sleeping apps".',
    ),
    (
      brand: 'Vivo / iQOO (FuntouchOS)',
      steps:
          'Settings → Battery → Background power consumption management → Alongside → "High background power usage". Enable Autostart.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Keep Alongside Alive on Your Phone',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Some phones stop GPS and crash detection when the screen locks. Follow your brand below:',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            for (final g in _guides)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.brand,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      g.steps,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AlongsideTheme.brandOrange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: openAppSettings,
                icon: const Icon(Icons.settings_rounded, size: 18),
                label: const Text('Open App Battery Settings'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
