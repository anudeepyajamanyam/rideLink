import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme.dart';

class RideSummarySheet extends StatelessWidget {
  const RideSummarySheet({
    super.key,
    required this.rideName,
    required this.distanceKm,
    required this.durationMinutes,
    required this.topSpeedKmh,
    required this.riderCount,
  });

  final String rideName;
  final double distanceKm;
  final int durationMinutes;
  final double topSpeedKmh;
  final int riderCount;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ride Summary',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              rideName,
              style: const TextStyle(
                fontSize: 14,
                color: AlongsideTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _StatTile(
                  label: 'DISTANCE',
                  value: '${distanceKm.toStringAsFixed(1)} km',
                ),
                const SizedBox(width: 10),
                _StatTile(
                  label: 'TIME',
                  value: '${durationMinutes}m',
                ),
                const SizedBox(width: 10),
                _StatTile(
                  label: 'TOP SPEED',
                  value: '${topSpeedKmh.round()} km/h',
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: () async {
                  final text =
                      'Completed "$rideName" with $riderCount riders on Alongside!\n'
                      'Distance: ${distanceKm.toStringAsFixed(1)} km · Time: ${durationMinutes}m · Top speed: ${topSpeedKmh.round()} km/h';
                  try {
                    await Share.share(text, subject: 'Alongside Summary: $rideName');
                  } catch (_) {}
                },
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share Ride Summary'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AlongsideTheme.bgDark,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: AlongsideTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
