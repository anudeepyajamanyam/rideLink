import 'package:flutter/material.dart';
import 'theme.dart';

enum AlongsideStatusTone { neutral, success, warning, emergency, brand }

class AlongsideStatusPill extends StatelessWidget {
  const AlongsideStatusPill({
    super.key,
    required this.label,
    required this.icon,
    this.tone = AlongsideStatusTone.neutral,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final AlongsideStatusTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      AlongsideStatusTone.success => AlongsideTheme.successGreen,
      AlongsideStatusTone.warning => AlongsideTheme.warningAmber,
      AlongsideStatusTone.emergency => AlongsideTheme.emergencyRed,
      AlongsideStatusTone.brand => AlongsideTheme.brandOrange,
      AlongsideStatusTone.neutral => AlongsideTheme.slate,
    };

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tone == AlongsideStatusTone.warning
                    ? AlongsideTheme.midnight
                    : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AlongsideOfflineBanner extends StatelessWidget {
  const AlongsideOfflineBanner({
    super.key,
    this.message = 'Offline mode: cached maps and local safety tools remain ready.',
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AlongsideTheme.warningAmber.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AlongsideTheme.warningAmber.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 18,
            color: AlongsideTheme.midnight,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AlongsideTheme.midnight,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}

class AlongsideStateBox extends StatelessWidget {
  const AlongsideStateBox({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.tone = AlongsideStatusTone.neutral,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AlongsideStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      AlongsideStatusTone.success => AlongsideTheme.successGreen,
      AlongsideStatusTone.warning => AlongsideTheme.warningAmber,
      AlongsideStatusTone.emergency => AlongsideTheme.emergencyRed,
      AlongsideStatusTone.brand => AlongsideTheme.brandOrange,
      AlongsideStatusTone.neutral => AlongsideTheme.deepNavy,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, size: 26, color: color),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AlongsideTheme.slate,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
