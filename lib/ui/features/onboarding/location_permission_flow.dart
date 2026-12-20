import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme.dart';

/// Two-step runtime location permission flow + notification permission:
/// 1. Request foreground location (`locationWhenInUse`).
/// 2. Explain in plain language why background location ("Allow all the time")
///    is needed while the phone is locked inside a pocket, then request
///    `locationAlways`.
/// 3. Request `notification` permission for active ride status, check-in, and
///    safety alerts on Android 13+.
class LocationPermissionFlow {
  static Future<bool> requestNotifications() async {
    final status = await Permission.notification.status;
    if (status.isGranted) return true;
    final res = await Permission.notification.request();
    return res.isGranted;
  }

  static Future<bool> requestTwoStepLocation(BuildContext context) async {
    // Step 1: foreground location first (Android 11+ requirement).
    var fg = await Permission.locationWhenInUse.status;
    if (!fg.isGranted) {
      fg = await Permission.locationWhenInUse.request();
    }
    if (!fg.isGranted) return false;

    // Step 2: check if background location is already granted.
    final bg = await Permission.locationAlways.status;
    if (bg.isGranted) {
      await requestNotifications();
      return true;
    }

    if (!context.mounted) return true;
    final shouldAskBg = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const _BackgroundLocationRationaleSheet(),
    );

    if (shouldAskBg == true) {
      await Permission.locationAlways.request();
    }
    await requestNotifications();
    return true;
  }
}

class _BackgroundLocationRationaleSheet extends StatelessWidget {
  const _BackgroundLocationRationaleSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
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
            const SizedBox(height: 18),
            const Icon(
              Icons.location_on_rounded,
              color: AlongsideTheme.brandOrange,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              'Keep tracking with screen off',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'When your phone is locked in your jacket or tank bag, Android pauses GPS unless you select "Allow all the time". Alongside uses background location only during an active ride so your pack sees your position and crash alerts include your exact coordinates.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 16),
            const _Bullet(text: 'Active ride only — never tracked when idle'),
            const _Bullet(text: 'Not visible publicly — only your active ride group'),
            const _Bullet(text: 'You can revoke anytime in Android Settings'),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AlongsideTheme.brandOrange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Continue to Settings',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not now (foreground only)'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 18,
            color: AlongsideTheme.successGreen,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
