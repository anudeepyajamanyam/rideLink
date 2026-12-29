import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/services/sos_service.dart';
import '../../services/audio_router_service.dart';
import '../../services/overpass_pitstop_service.dart';
import '../../services/room_sync_service.dart';
import '../core/theme.dart';
import '../features/safety/crash_detection_pill.dart';
import 'intercom_pairing_sheet.dart';
import 'pitstop_picker_sheet.dart';
import 'rider_map_widget.dart';
import 'room_roster_sheet.dart';

/// Minimalistic, glove-friendly ride cockpit with full-bleed map,
/// compact top bar, sleek bottom voice dock, and popup Quick Alerts sheet.
class RiderCockpitScreen extends StatefulWidget {
  const RiderCockpitScreen({
    super.key,
    required this.roomSync,
    required this.overpassService,
    this.onCreateOrJoinRoom,
    this.onExitCockpit,
    this.onTriggerSos,
    this.isCrashDetectionActive = false,
    this.onCrashDetectionChanged,
    this.forceFallbackMap = false,
    this.skipInitialGps = false,
  });

  final RoomSyncService roomSync;
  final OverpassPitstopService overpassService;
  final VoidCallback? onCreateOrJoinRoom;
  final VoidCallback? onExitCockpit;
  final Future<SosDispatchResult> Function({bool silent, String source})?
      onTriggerSos;
  final bool isCrashDetectionActive;
  final ValueChanged<bool>? onCrashDetectionChanged;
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

  Future<void> _confirmAndTriggerSos() async {
    final onTrigger = widget.onTriggerSos;
    if (onTrigger == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Trigger SOS Alert?'),
        content: const Text(
          'Alerts your ride room relay, emails saved emergency contacts (if configured), and opens the SMS composer fallback.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send SOS'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final result = await onTrigger(silent: false, source: 'cockpit');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('SOS Dispatch Status'),
        content: Text(result.summary),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _openAlertsSheet() {
    final surface = Theme.of(context).colorScheme.surface;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quick Alerts',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _CockpitAlertTile(
                      label: 'All Good',
                      icon: Icons.thumb_up_alt_rounded,
                      color: const Color(0xFF10B981),
                      onTap: () {
                        Navigator.pop(ctx);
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
                        Navigator.pop(ctx);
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
                        Navigator.pop(ctx);
                        _openPitstopPicker(PitstopType.pitStop);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _CockpitAlertTile(
                      label: 'Slow Down',
                      icon: Icons.speed_rounded,
                      color: const Color(0xFFF97316),
                      onTap: () {
                        Navigator.pop(ctx);
                        _announceQuickAlert(
                          'Slow Down',
                          'Slow down ahead. Keep safe distance.',
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CockpitAlertTile(
                      label: 'Police Ahead',
                      icon: Icons.local_police_rounded,
                      color: const Color(0xFF6366F1),
                      onTap: () {
                        Navigator.pop(ctx);
                        _announceQuickAlert(
                          'Police Ahead',
                          'Heads up, police checkpoint ahead.',
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CockpitAlertTile(
                      label: 'Need Help',
                      icon: Icons.warning_amber_rounded,
                      color: const Color(0xFFEF4444),
                      onTap: () {
                        Navigator.pop(ctx);
                        _announceQuickAlert(
                          'Need Help',
                          'Breakdown or issue reported. Please regroup.',
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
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
          backgroundColor: theme.scaffoldBackgroundColor,
          body: Stack(
            children: [
              // Full-bleed Map Canvas
              Positioned.fill(
                child: RiderMapWidget(
                  roomSync: widget.roomSync,
                  onLocateMe: widget.roomSync.refreshSelfLocation,
                  forceFallbackMap: widget.forceFallbackMap,
                ),
              ),

              // Minimalistic Floating Top Pill Bar
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: surface.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: hairline),
                          boxShadow: AlongsideTheme.softShadow,
                        ),
                        child: Row(
                          children: [
                            if (widget.onExitCockpit != null) ...[
                              Material(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(13),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: widget.onExitCockpit,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 42,
                                      minWidth: 74,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.arrow_back_rounded,
                                          size: 17,
                                          color: onSurface,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Exit',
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
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(13),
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
                                  constraints:
                                      const BoxConstraints(minHeight: 42),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  alignment: Alignment.center,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.share_rounded,
                                        size: 15,
                                        color: AlongsideTheme.brandOrange,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          room?.code ?? 'Join Room',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: onSurface,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Material(
                              color: chipBg,
                              borderRadius: BorderRadius.circular(13),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(13),
                                onTap: _openRosterSheet,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 42,
                                    minWidth: 50,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.groups_rounded,
                                        size: 16,
                                        color: Color(0xFF0284C7),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${members.length}',
                                        style: TextStyle(
                                          color: onSurface,
                                          fontSize: 13,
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
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Material(
                            color: savedGear != null
                                ? const Color(0xFF10B981).withValues(alpha: 0.16)
                                : surface.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: _openPairingSheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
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
                                      size: 15,
                                      color: savedGear != null
                                          ? const Color(0xFF047857)
                                          : AlongsideTheme.brandOrange,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      savedGear != null
                                          ? '${savedGear.name} • Saved'
                                          : 'Connect Intercom',
                                      style: TextStyle(
                                        color: savedGear != null
                                            ? const Color(0xFF065F46)
                                            : onSurface,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (widget.onCrashDetectionChanged != null)
                            CrashDetectionPill(
                              isActive: widget.isCrashDetectionActive,
                              onChanged: widget.onCrashDetectionChanged!,
                            ),
                          if (widget.onTriggerSos != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB91C1C),
                                minimumSize: const Size(56, 48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              onPressed: _confirmAndTriggerSos,
                              icon: const Icon(Icons.sos_rounded, size: 16),
                              label: const Text(
                                'SOS',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Minimalistic Floating Bottom Bar: Mic + Speaker/Headset + Alerts Popup
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: surface.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: hairline),
                      boxShadow: AlongsideTheme.softShadow,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: SizedBox(
                            height: 56,
                            child: FilledButton.icon(
                              onPressed: () {
                                HapticFeedback.mediumImpact();
                                widget.roomSync.toggleOpenMic();
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: isMicLive
                                    ? const Color(0xFF047857)
                                    : (isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFF475569)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: Icon(
                                isMicLive
                                    ? Icons.mic_rounded
                                    : Icons.mic_off_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                              label: Text(
                                isMicLive ? 'LIVE' : 'MUTED',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 56,
                          child: Semantics(
                            button: true,
                            label: isSpeakerMode
                                ? 'Switch audio to headset'
                                : 'Switch audio to phone speaker',
                            child: OutlinedButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                widget.roomSync.toggleAudioRoute();
                              },
                              style: OutlinedButton.styleFrom(
                                backgroundColor: chipBg,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                side: BorderSide(
                                  color: isSpeakerMode
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFF0369A1),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Icon(
                                isSpeakerMode
                                    ? Icons.volume_up_rounded
                                    : Icons.headset_mic_rounded,
                                size: 22,
                                color: isSpeakerMode
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF0369A1),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 56,
                            child: FilledButton.tonalIcon(
                              onPressed: _openAlertsSheet,
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(
                                Icons.campaign_rounded,
                                size: 19,
                              ),
                              label: const Text(
                                'Alerts',
                                style: TextStyle(
                                  fontSize: 13,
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
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 1.2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 21),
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
