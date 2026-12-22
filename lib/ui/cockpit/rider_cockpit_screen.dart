import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/audio_router_service.dart';
import '../../services/overpass_pitstop_service.dart';
import '../../services/room_sync_service.dart';
import '../core/theme.dart';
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

  Future<void> _announceQuickAlert(String label, String spokenMessage) async {
    HapticFeedback.mediumImpact();
    await widget.roomSync.voiceAnnouncer.speak(spokenMessage);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$label announced'),
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final surface = theme.colorScheme.surface;
    final onSurface = theme.colorScheme.onSurface;
    final hairline =
        isDark ? AlongsideTheme.hairlineDark : AlongsideTheme.hairlineLight;
    final chipBg =
        isDark ? AlongsideTheme.midnightElevated : AlongsideTheme.warmIvory;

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
          backgroundColor: scaffoldBg,
          body: Column(
            children: [
              // Live Map Canvas + Glove-Friendly Floating Header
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
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Row 1: Glove-friendly Exit + Room Code + Riders Count
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: surface.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: hairline),
                                boxShadow: AlongsideTheme.softShadow,
                              ),
                              child: Row(
                                children: [
                                  if (widget.onExitCockpit != null) ...[
                                    Material(
                                      color: chipBg,
                                      borderRadius: BorderRadius.circular(14),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: widget.onExitCockpit,
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 44,
                                            minWidth: 82,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.arrow_back_rounded,
                                                size: 18,
                                                color: onSurface,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Exit',
                                                style: TextStyle(
                                                  color: onSurface,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: Material(
                                      color: chipBg,
                                      borderRadius: BorderRadius.circular(14),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () {
                                          if (room != null) {
                                            Clipboard.setData(
                                              ClipboardData(text: room.code),
                                            );
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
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
                                          constraints: const BoxConstraints(
                                            minHeight: 44,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              const Icon(
                                                Icons.share_rounded,
                                                size: 16,
                                                color: AlongsideTheme.brandOrange,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  room?.code ?? 'Join Room',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: onSurface,
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Material(
                                    color: chipBg,
                                    borderRadius: BorderRadius.circular(14),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: _openRosterSheet,
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 44,
                                          minWidth: 56,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.groups_rounded,
                                              size: 17,
                                              color: Color(0xFF0284C7),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              '${members.length}',
                                              style: TextStyle(
                                                color: onSurface,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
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
                            const SizedBox(height: 8),
                            // Row 2: Bluetooth Gear Pill (clean, never truncated)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Material(
                                color: savedGear != null
                                    ? const Color(0xFF10B981)
                                        .withValues(alpha: 0.16)
                                    : surface.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(999),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _openPairingSheet,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: savedGear != null
                                            ? const Color(0xFF10B981)
                                            : hairline,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          savedGear != null
                                              ? Icons.headset_mic_rounded
                                              : Icons.add_rounded,
                                          size: 16,
                                          color: savedGear != null
                                              ? const Color(0xFF10B981)
                                              : AlongsideTheme.brandOrange,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          savedGear != null
                                              ? '${savedGear.name} • Connected'
                                              : 'Connect Intercom',
                                          style: TextStyle(
                                            color: savedGear != null
                                                ? const Color(0xFF059669)
                                                : onSurface,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom Cockpit Dock (theme-matched, spacious 2x3 quick alerts)
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: surface,
                  border: Border(top: BorderSide(color: hairline)),
                  boxShadow: AlongsideTheme.softShadow,
                ),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Voice Control Row: Open Mic Live/Muted + Audio Route Pill
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: SizedBox(
                              height: 54,
                              child: FilledButton.icon(
                                onPressed: () {
                                  HapticFeedback.mediumImpact();
                                  widget.roomSync.toggleOpenMic();
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: isMicLive
                                      ? const Color(0xFF10B981)
                                      : (isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFF475569)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                icon: Icon(
                                  isMicLive
                                      ? Icons.mic_rounded
                                      : Icons.mic_off_rounded,
                                  size: 23,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  isMicLive ? 'MIC LIVE' : 'MIC MUTED',
                                  style: const TextStyle(
                                    fontSize: 14.5,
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
                              height: 54,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  widget.roomSync.toggleAudioRoute();
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: chipBg,
                                  side: BorderSide(
                                    color: isSpeakerMode
                                        ? const Color(0xFFF59E0B)
                                        : const Color(0xFF0284C7),
                                    width: 1.4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                icon: Icon(
                                  isSpeakerMode
                                      ? Icons.volume_up_rounded
                                      : Icons.headset_mic_rounded,
                                  size: 19,
                                  color: isSpeakerMode
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF0284C7),
                                ),
                                label: Text(
                                  isSpeakerMode ? 'Speaker' : 'Headset',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: onSurface,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      // Row 1 of Quick Alerts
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
                          const SizedBox(width: 8),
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
                          const SizedBox(width: 8),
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
                      const SizedBox(height: 8),
                      // Row 2 of Quick Alerts
                      Row(
                        children: [
                          Expanded(
                            child: _CockpitAlertTile(
                              label: 'Slow Down',
                              icon: Icons.speed_rounded,
                              color: const Color(0xFFF97316),
                              onTap: () => _announceQuickAlert(
                                'Slow Down',
                                'Slow down ahead. Keep safe distance.',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _CockpitAlertTile(
                              label: 'Police Ahead',
                              icon: Icons.local_police_rounded,
                              color: const Color(0xFF6366F1),
                              onTap: () => _announceQuickAlert(
                                'Police Ahead',
                                'Heads up, police checkpoint ahead.',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _CockpitAlertTile(
                              label: 'Need Help',
                              icon: Icons.warning_amber_rounded,
                              color: const Color(0xFFEF4444),
                              onTap: () => _announceQuickAlert(
                                'Need Help',
                                'Breakdown or issue reported. Please regroup.',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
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
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.55), width: 1.2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: onSurface,
                  fontSize: 11.5,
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
