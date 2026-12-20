import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../models/intercom_prototype_state.dart';

class RoomsSwitcherSheet extends StatelessWidget {
  const RoomsSwitcherSheet({
    super.key,
    required this.rooms,
    required this.onSwitch,
    required this.onAddRoom,
  });

  final List<IntercomRoomSlot> rooms;
  final ValueChanged<int> onSwitch;
  final VoidCallback onAddRoom;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your rooms',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            if (rooms.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No active rooms yet. Add a room to get started.',
                  style: TextStyle(color: AlongsideTheme.slate),
                ),
              )
            else
              ...List.generate(rooms.length, (i) {
                final r = rooms[i];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    r.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${r.type.label} · ${r.isLive ? 'Live' : 'Standby'} · ${r.code}',
                  ),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(84, 42),
                      backgroundColor: r.isLive
                          ? AlongsideTheme.successGreen.withValues(alpha: 0.16)
                          : AlongsideTheme.brandOrange,
                      foregroundColor:
                          r.isLive ? AlongsideTheme.successGreen : Colors.white,
                    ),
                    onPressed: () {
                      onSwitch(i);
                      Navigator.pop(context);
                    },
                    child: Text(r.isLive ? 'Live' : 'Go live'),
                  ),
                );
              }),
            const SizedBox(height: 8),
            const Text(
              'Up to 3 rooms. One is live. Others stay on standby and only deliver alerts like SOS and Fuel stop.',
              style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: rooms.length >= IntercomPrototypeController.maxRooms
                    ? null
                    : () {
                        Navigator.pop(context);
                        onAddRoom();
                      },
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  rooms.length >= IntercomPrototypeController.maxRooms
                      ? 'Limit reached (3 rooms)'
                      : 'Add room',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PrototypeCrashCountdownSheet extends StatefulWidget {
  const PrototypeCrashCountdownSheet({
    super.key,
    this.seconds = 30,
    required this.onEscalate,
    required this.onCancel,
  });

  final int seconds;
  final VoidCallback onEscalate;
  final VoidCallback onCancel;

  @override
  State<PrototypeCrashCountdownSheet> createState() =>
      _PrototypeCrashCountdownSheetState();
}

class _PrototypeCrashCountdownSheetState
    extends State<PrototypeCrashCountdownSheet> {
  late int _remaining = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _remaining--);
      if (_remaining <= 0) {
        t.cancel();
        Navigator.pop(context);
        widget.onEscalate();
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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Crash detected',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AlongsideTheme.emergencyRed,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$_remaining',
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Text(
              'Alerting the pack and your trusted contact with your location.',
              style: TextStyle(fontSize: 13.5, color: AlongsideTheme.slate),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: () {
                  _timer?.cancel();
                  Navigator.pop(context);
                  widget.onCancel();
                },
                child: const Text("I'm OK, cancel"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PrototypeRideSummarySheet extends StatelessWidget {
  const PrototypeRideSummarySheet({
    super.key,
    required this.dataUsedMb,
    required this.onShare,
    required this.onDone,
  });

  final double dataUsedMb;
  final VoidCallback onShare;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ride summary',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            _SummaryRow(label: 'Data used this ride', value: '${dataUsedMb.toStringAsFixed(1)} MB'),
            const _SummaryRow(label: 'Audio mode', value: 'Group Intercom'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onShare,
                    child: const Text('Share recap'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      onDone();
                    },
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AlongsideTheme.slate)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
