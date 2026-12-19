import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/audio_router_service.dart';
import '../../services/overpass_pitstop_service.dart';
import '../../services/room_sync_service.dart';
import 'intercom_pairing_sheet.dart';
import 'pitstop_picker_sheet.dart';
import 'rider_map_widget.dart';
import 'room_roster_sheet.dart';

class RiderCockpitScreen extends StatefulWidget {
  const RiderCockpitScreen({
    super.key,
    required this.roomSync,
    required this.overpassService,
    this.onCreateOrJoinRoom,
    this.onExitCockpit,
    this.forceFallbackMap = false,
    this.skipInitialGps = false,
  });

  final RoomSyncService roomSync;
  final OverpassPitstopService overpassService;
  final VoidCallback? onCreateOrJoinRoom;
  final VoidCallback? onExitCockpit;
  final bool forceFallbackMap;
  final bool skipInitialGps;

  @override
  State<RiderCockpitScreen> createState() => _RiderCockpitScreenState();
}

class _RiderCockpitScreenState extends State<RiderCockpitScreen> {
  @override
  void initState() {
    super.initState();
    widget.roomSync.initializePreferences(
      fetchLocation: !widget.skipInitialGps,
    );
  }

  void _openPairingSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => IntercomPairingSheet(
        audioRouter: widget.roomSync.audioRouter,
      ),
    );
  }

  void _openRosterSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RoomRosterSheet(roomSync: widget.roomSync),
    );
  }

  Future<void> _openPitstopPicker(PitstopType type) async {
    final pos = await widget.roomSync.refreshSelfLocation();
    final lat = pos?.latitude ?? 12.9716;
    final lon = pos?.longitude ?? 77.5946;
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PitstopPickerSheet(
        type: type,
        lat: lat,
        lon: lon,
        overpassService: widget.overpassService,
        onSelected: (stop) {
          if (type == PitstopType.fuel) {
            widget.roomSync.sendFuelStopAlert(stop);
          } else {
            widget.roomSync.sendPitStopAlert(stop);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.roomSync,
      builder: (context, _) {
        final room = widget.roomSync.group;
        final members = widget.roomSync.members;
        final audioRouter = widget.roomSync.audioRouter;
        final savedGear = audioRouter.savedHeadset;
        final isMicLive = widget.roomSync.isMicLive;
        final isSpeakerMode =
            audioRouter.audioMode == CockpitAudioMode.phoneSpeaker;

        return Scaffold(
          backgroundColor: const Color(0xFF0A0D12),
          body: Column(
            children: [
              // Center Map Canvas (Fills all remaining space cleanly) + Top Floating Bar
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RiderMapWidget(
                        roomSync: widget.roomSync,
                        onLocateMe: widget.roomSync.refreshSelfLocation,
                        forceFallbackMap: widget.forceFallbackMap,
                      ),
                    ),
                    // Top Floating Bar
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xD9111827),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFF334155)),
                          ),
                          child: Row(
                            children: [
                              if (widget.onExitCockpit != null) ...[
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: widget.onExitCockpit,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E293B),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.arrow_back_ios_new_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Exit',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              // Room Code / Share Pill
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () {
                                  if (room != null) {
                                    Clipboard.setData(
                                      ClipboardData(text: room.code),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Room code ${room.code} copied!',
                                        ),
                                      ),
                                    );
                                  } else {
                                    widget.onCreateOrJoinRoom?.call();
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.share_rounded,
                                        size: 14,
                                        color: Color(0xFFF97316),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        room?.code ?? 'Join Room',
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
                              const SizedBox(width: 6),

                              // Connected Riders Count Badge
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: _openRosterSheet,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.groups_rounded,
                                        size: 15,
                                        color: Color(0xFF38BDF8),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${members.length}',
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
                              const SizedBox(width: 6),

                              // Conditional Bluetooth Gear Pill
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _openPairingSheet,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: savedGear != null
                                          ? const Color(0x2610B981)
                                          : const Color(0xFF1E293B),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: savedGear != null
                                            ? const Color(0xFF10B981)
                                            : const Color(0xFF475569),
                                      ),
                                    ),
                                    child: Text(
                                      savedGear != null
                                          ? '🎧 ${savedGear.name} • Connected'
                                          : '+ Connect Intercom',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: savedGear != null
                                            ? const Color(0xFF10B981)
                                            : Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom Cockpit Dock (Natural height, zero overlap)
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF131822),
                  border: Border(
                    top: BorderSide(color: Color(0xFF273244)),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                      // Voice Control Row: Open Mic Live/Muted + Audio Route Pill
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: SizedBox(
                              height: 58,
                              child: FilledButton.icon(
                                onPressed: () {
                                  HapticFeedback.mediumImpact();
                                  widget.roomSync.toggleOpenMic();
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: isMicLive
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF334155),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                icon: Icon(
                                  isMicLive
                                      ? Icons.mic_rounded
                                      : Icons.mic_off_rounded,
                                  size: 26,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  isMicLive ? 'MIC LIVE (VOX)' : 'MIC MUTED',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.4,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: SizedBox(
                              height: 58,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  widget.roomSync.toggleAudioRoute();
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E293B),
                                  side: BorderSide(
                                    color: isSpeakerMode
                                        ? const Color(0xFFF59E0B)
                                        : const Color(0xFF38BDF8),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                icon: Icon(
                                  isSpeakerMode
                                      ? Icons.volume_up_rounded
                                      : Icons.headset_mic_rounded,
                                  size: 20,
                                  color: isSpeakerMode
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF38BDF8),
                                ),
                                label: Text(
                                  isSpeakerMode ? 'Speaker' : 'Headset',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // 3 Oversized Alert Tiles (min height 68px)
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _CockpitAlertTile(
                              label: 'All Good',
                              icon: Icons.thumb_up_alt_rounded,
                              color: const Color(0xFF10B981),
                              onTap: () {
                                HapticFeedback.lightImpact();
                                widget.roomSync.sendAllGoodAlert();
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CockpitAlertTile(
                              label: 'Fuel Stop',
                              icon: Icons.local_gas_station_rounded,
                              color: const Color(0xFFF59E0B),
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                _openPitstopPicker(PitstopType.fuel);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CockpitAlertTile(
                              label: 'Pit Stop',
                              icon: Icons.local_cafe_rounded,
                              color: const Color(0xFF06B6D4),
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                _openPitstopPicker(PitstopType.pitStop);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CockpitAlertTile extends StatelessWidget {
  const _CockpitAlertTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.7), width: 1.4),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
