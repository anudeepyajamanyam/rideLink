import 'package:flutter/material.dart';

/// Compact indicator showing whether Crash Detection is active.
/// Tapping when ON asks for confirmation before turning it OFF (Decision 3).
class CrashDetectionPill extends StatelessWidget {
  const CrashDetectionPill({
    super.key,
    required this.isActive,
    required this.onChanged,
  });

  final bool isActive;
  final ValueChanged<bool> onChanged;

  Future<void> _handleTap(BuildContext context) async {
    if (!isActive) {
      onChanged(true);
      return;
    }
    final confirmOff = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Turn off Crash Detection?'),
        content: const Text(
          'You will not receive automatic impact alerts or the "Are you OK?" countdown during this trip.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep ON'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Turn OFF'),
          ),
        ],
      ),
    );
    if (confirmOff == true) {
      onChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = isActive ? const Color(0xFF047857) : const Color(0xFF475569);
    return Semantics(
      button: true,
      toggled: isActive,
      label: isActive
          ? 'Crash detection ON. Tap to turn off.'
          : 'Crash detection OFF. Tap to turn on.',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _handleTap(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isActive ? Icons.health_and_safety_rounded : Icons.shield_outlined,
                  size: 15,
                  color: Colors.white,
                ),
                const SizedBox(width: 5),
                Text(
                  isActive ? 'Crash ON' : 'Crash OFF',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
