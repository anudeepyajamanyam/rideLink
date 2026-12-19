import 'package:flutter/material.dart';
import '../../services/overpass_pitstop_service.dart';

class PitstopPickerSheet extends StatefulWidget {
  const PitstopPickerSheet({
    super.key,
    required this.type,
    required this.lat,
    required this.lon,
    required this.overpassService,
    required this.onSelected,
  });

  final PitstopType type;
  final double lat;
  final double lon;
  final OverpassPitstopService overpassService;
  final ValueChanged<PitstopCandidate> onSelected;

  @override
  State<PitstopPickerSheet> createState() => _PitstopPickerSheetState();
}

class _PitstopPickerSheetState extends State<PitstopPickerSheet> {
  late Future<List<PitstopCandidate>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.type == PitstopType.fuel
        ? widget.overpassService.fetchNearestFuelStops(
            lat: widget.lat,
            lon: widget.lon,
          )
        : widget.overpassService.fetchNearestPitStops(
            lat: widget.lat,
            lon: widget.lon,
          );
  }

  @override
  Widget build(BuildContext context) {
    final isFuel = widget.type == PitstopType.fuel;
    final accent = isFuel ? const Color(0xFFF59E0B) : const Color(0xFF06B6D4);

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF131822),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isFuel ? Icons.local_gas_station_rounded : Icons.local_cafe_rounded,
                color: accent,
                size: 26,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isFuel
                      ? 'Nearest Petrol Pumps (5 km)'
                      : 'Nearest Tea & Food Stops (3 km)',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Powered by OpenStreetMap Overpass · Tap to pin & announce to pack',
            style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 14),
          FutureBuilder<List<PitstopCandidate>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = snap.data ?? const [];
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      const Text(
                        'No stops returned nearby (offline or sparse OSM area).',
                        style: TextStyle(color: Color(0xFFCBD5E1)),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () {
                          widget.onSelected(
                            PitstopCandidate(
                              id: 'manual_${DateTime.now().millisecondsSinceEpoch}',
                              name: isFuel ? 'Nearest Fuel Stop' : 'Highway Chai Point',
                              type: widget.type,
                              lat: widget.lat,
                              lon: widget.lon,
                              distanceMeters: 0,
                            ),
                          );
                          Navigator.pop(context);
                        },
                        style: FilledButton.styleFrom(backgroundColor: accent),
                        icon: const Icon(Icons.pin_drop_rounded),
                        label: Text(
                          isFuel ? 'Broadcast Fuel Alert Here' : 'Broadcast Pit Stop Here',
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: items.map((item) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B2230),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF2C3649)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: accent.withValues(alpha: 0.16),
                        child: Icon(
                          isFuel
                              ? Icons.local_gas_station_rounded
                              : Icons.restaurant_rounded,
                          color: accent,
                        ),
                      ),
                      title: Text(
                        '${item.name} — ${item.distanceLabel}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      subtitle: item.subtitle.isNotEmpty
                          ? Text(
                              item.subtitle,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF94A3B8),
                              ),
                            )
                          : null,
                      trailing: Icon(Icons.campaign_rounded, color: accent),
                      onTap: () {
                        widget.onSelected(item);
                        Navigator.pop(context);
                      },
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
