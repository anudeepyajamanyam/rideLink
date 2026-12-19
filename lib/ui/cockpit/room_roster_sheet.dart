import 'package:flutter/material.dart';
import '../../domain/models/rider.dart';
import '../../services/overpass_pitstop_service.dart';
import '../../services/room_sync_service.dart';

class RoomRosterSheet extends StatelessWidget {
  const RoomRosterSheet({super.key, required this.roomSync});

  final RoomSyncService roomSync;

  @override
  Widget build(BuildContext context) {
    final members = roomSync.members;
    final selfPos = roomSync.selfPosition;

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
              const Icon(Icons.groups_rounded, color: Color(0xFFF97316)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pack Roster (${members.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              if (roomSync.group != null)
                Chip(
                  backgroundColor: const Color(0xFF1E293B),
                  label: Text(
                    roomSync.group!.code,
                    style: const TextStyle(
                      color: Color(0xFFF97316),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (members.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No riders connected yet. Create or join a room to ride together.',
                style: TextStyle(color: Color(0xFF94A3B8)),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: members.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final r = members[index];
                  final distText = _distanceLabel(r, selfPos);
                  final isHeadset =
                      !r.intercomBrand.toLowerCase().contains('phone');
                  final hasSos = roomSync.pins.any(
                    (p) => p.type.name == 'sos' && p.createdBy == r.uid,
                  );
                  final status = hasSos
                      ? 'SOS'
                      : r.isCurrentUser
                          ? roomSync.selfStatus
                          : 'Riding';

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B2230),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF2C3649)),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: r.isSpeaking
                              ? const Color(0xFF10B981)
                              : const Color(0xFF334155),
                          child: Text(
                            r.displayName.isNotEmpty
                                ? r.displayName[0].toUpperCase()
                                : 'R',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r.displayName}${r.isCurrentUser ? ' (You)' : ''}',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$distText · ${isHeadset ? '🎧 Headset' : '📱 Phone'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: hasSos
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _distanceLabel(Rider r, dynamic selfPos) {
    if (r.isCurrentUser) return '0 m';
    if (selfPos == null) {
      return '${r.speedKmh.round()} km/h';
    }
    final meters = OverpassPitstopService.haversineMeters(
      selfPos.latitude,
      selfPos.longitude,
      r.lat,
      r.lng,
    );
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km away';
    }
    return '${meters.round()} m away';
  }
}
