import 'package:flutter/material.dart';
import '../../../core/theme.dart';

/// Distraction-free cockpit shown in Ride Mode while moving:
/// huge 64dp+ Hold-to-Talk orb, live speed, and Exit Ride Mode / SOS only.
class RideModeOverlay extends StatelessWidget {
  const RideModeOverlay({
    super.key,
    required this.speedKmh,
    required this.isPttPressed,
    required this.onPttDown,
    required this.onPttUp,
    required this.onExitRideMode,
  });

  final double speedKmh;
  final bool isPttPressed;
  final VoidCallback onPttDown;
  final VoidCallback onPttUp;
  final VoidCallback onExitRideMode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AlongsideTheme.accentGreenSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'RIDE MODE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AlongsideTheme.accentGreen,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      onPressed: onExitRideMode,
                      child: const Text('Planning Mode'),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                '${speedKmh.round()}',
                style: const TextStyle(
                  fontSize: 76,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -2,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const Text(
                'KM/H',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  color: AlongsideTheme.textSecondary,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTapDown: (_) => onPttDown(),
                onTapUp: (_) => onPttUp(),
                onTapCancel: onPttUp,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 210,
                  height: 210,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isPttPressed
                        ? const Color(0xFFB83B0E)
                        : AlongsideTheme.accentAmber,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33D94A16),
                        blurRadius: 28,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Text(
                    isPttPressed ? 'TALKING' : 'HOLD TO TALK',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
