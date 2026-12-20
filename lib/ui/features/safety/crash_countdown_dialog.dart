import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme.dart';

/// 20-second "Are you OK?" crash countdown modal.
/// Returns `true` if SOS should be sent (countdown expired or user tapped Send SOS),
/// or `false` if the rider cancelled ("I'm OK").
class CrashCountdownDialog extends StatefulWidget {
  const CrashCountdownDialog({
    super.key,
    this.initialSeconds = 20,
  });

  final int initialSeconds;

  @override
  State<CrashCountdownDialog> createState() => _CrashCountdownDialogState();
}

class _CrashCountdownDialogState extends State<CrashCountdownDialog> {
  late int _secondsLeft;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.initialSeconds;
    HapticFeedback.heavyImpact();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        Navigator.of(context).pop(true);
      } else {
        setState(() => _secondsLeft--);
        HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _secondsLeft / widget.initialSeconds;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: AlongsideTheme.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: const Row(
          children: [
            Icon(Icons.warning_rounded, color: AlongsideTheme.accentRed, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Impact detected — Are you OK?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Sending SOS with your live location and Emergency Card to your group & contacts in:',
              style: TextStyle(
                fontSize: 13,
                color: AlongsideTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 7,
                    backgroundColor: AlongsideTheme.surfaceElevated,
                    color: AlongsideTheme.accentRed,
                  ),
                ),
                Text(
                  '$_secondsLeft',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: AlongsideTheme.accentRed,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Send SOS Now',
              style: TextStyle(
                color: AlongsideTheme.accentRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AlongsideTheme.accentGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("I'm OK · Cancel"),
          ),
        ],
      ),
    );
  }
}
