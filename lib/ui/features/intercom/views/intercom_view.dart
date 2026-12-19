import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../data/services/emergency_card_repository.dart';
import '../../../../data/services/network_resilience_service.dart';
import '../../../../domain/models/rider.dart';
import '../../../../domain/models/rider_profile.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../../safety/emergency_card_sheet.dart';
import '../view_models/intercom_view_model.dart';
import 'add_members_sheet.dart';
import 'audio_sharing_sheet.dart';
import 'bluetooth_wizard_sheet.dart';

class IntercomView extends StatefulWidget {
  const IntercomView({
    super.key,
    required this.viewModel,
    this.emergencyCardRepository,
    this.onOpenRideMode,
    this.riderProfile,
    this.onProfileUpdated,
  });

  final IntercomViewModel viewModel;
  final EmergencyCardRepository? emergencyCardRepository;
  final VoidCallback? onOpenRideMode;
  final RiderProfile? riderProfile;
  final ValueChanged<RiderProfile>? onProfileUpdated;

  @override
  State<IntercomView> createState() => _IntercomViewState();
}

class _IntercomViewState extends State<IntercomView> {
  static const _quickPings = [
    'All good',
    'Slow down',
    'Fuel stop',
    'Wait up',
    'Hazard',
  ];

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final group = viewModel.group;
        final members = viewModel.members;
        final activeSpeaking = viewModel.isPttPressed || viewModel.isOpenMic;
        final audioLabel = viewModel.selectedHeadset?.name ?? 'Phone / Earbuds';
        final audioState = viewModel.audioSharingState;

        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final surface = theme.colorScheme.surface;
        final onSurface = theme.colorScheme.onSurface;
        final borderColor =
            isDark ? RideLinkTheme.hairlineDark : RideLinkTheme.hairlineLight;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                // Clean Screen 8 Header
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            group?.name ?? 'Intercom',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                              color: onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: viewModel.selectedHeadset != null
                                      ? RideLinkTheme.successGreen
                                      : RideLinkTheme.brandOrange,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  viewModel.selectedHeadset != null
                                      ? 'Connected · $audioLabel'
                                      : 'Tap AUDIO ROUTE to pair headset',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: RideLinkTheme.slate,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (widget.onOpenRideMode != null)
                      IconButton.outlined(
                        tooltip: 'Riding Cockpit HUD',
                        onPressed: widget.onOpenRideMode,
                        icon: const Icon(Icons.two_wheeler_rounded),
                      ),
                    const SizedBox(width: 6),
                    IconButton.outlined(
                      tooltip: 'Emergency Medical Card',
                      onPressed: () => _showEmergencyCardSheet(context),
                      icon: const Icon(
                        Icons.medical_information_outlined,
                        color: RideLinkTheme.emergencyRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Audio Route + Network + Room Actions Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _ConnectivityTile(
                              icon: Icons.bluetooth_audio_rounded,
                              label: 'AUDIO ROUTE',
                              value: audioLabel,
                              accent: viewModel.selectedHeadset != null
                                  ? RideLinkTheme.successGreen
                                  : RideLinkTheme.brandOrange,
                              onTap: () => _openBluetoothWizard(context),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 36,
                            color: borderColor,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          Expanded(
                            child: _ConnectivityTile(
                              icon: Icons.signal_cellular_alt_rounded,
                              label: 'NETWORK',
                              value:
                                  '${viewModel.signalQuality.label} · ${viewModel.bitrateKbps}k',
                              accent: viewModel.signalQuality ==
                                      SignalQuality.strong
                                  ? RideLinkTheme.successGreen
                                  : RideLinkTheme.warningAmber,
                              onTap: () => _showNetworkModeSheet(context),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      if (group == null)
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () =>
                                    _showGroupDialog(context, isJoin: false),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Create Room'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _showGroupDialog(context, isJoin: true),
                                icon: const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 18,
                                ),
                                label: const Text('Join Code / Link'),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => _openAddMembers(context),
                                icon: const Icon(Icons.person_add_rounded,
                                    size: 18),
                                label: const Text('Add Members / QR'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: viewModel.isVoiceRoomActive
                                  ? viewModel.toggleOpenMic
                                  : viewModel.toggleVoiceRoom,
                              icon: Icon(
                                viewModel.isVoiceRoomActive
                                    ? (viewModel.isOpenMic
                                        ? Icons.mic_rounded
                                        : Icons.mic_off_rounded)
                                    : Icons.headset_mic_rounded,
                                size: 18,
                              ),
                              label: Text(
                                viewModel.isVoiceRoomActive
                                    ? (viewModel.isOpenMic ? 'Mic ON' : 'Muted')
                                    : 'Connect',
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Centerpiece Green/Orange Waveform Voice Orb (Screen 8)
                Center(
                  child: Column(
                    children: [
                      BreathingVoiceRing(
                        isActive: viewModel.isVoiceRoomActive,
                        isSpeaking: activeSpeaking,
                        color: activeSpeaking
                            ? RideLinkTheme.brandOrange
                            : RideLinkTheme.successGreen,
                        child: TactileScale(
                          pressedScale: 0.94,
                          onTapDown: () {
                            if (viewModel.isVoiceRoomActive) {
                              HapticFeedback.mediumImpact();
                              viewModel.setPttPressed(true);
                            }
                          },
                          onTapUp: () {
                            if (viewModel.isVoiceRoomActive) {
                              viewModel.setPttPressed(false);
                            } else {
                              viewModel.toggleVoiceRoom();
                            }
                          },
                          onTapCancel: () {
                            if (viewModel.isVoiceRoomActive) {
                              viewModel.setPttPressed(false);
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 146,
                            height: 146,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: activeSpeaking
                                  ? RideLinkTheme.brandOrange
                                  : RideLinkTheme.successGreen,
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33159B75),
                                  blurRadius: 24,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  activeSpeaking
                                      ? Icons.graphic_eq_rounded
                                      : Icons.mic_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  activeSpeaking ? 'TALKING' : 'HOLD TO TALK',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        group != null
                            ? 'Group Chat · ${members.length} Rider${members.length == 1 ? '' : 's'}'
                            : 'Create or join a room to start voice chat',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Music Sharing & Pack DJ Card (Screen 8)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _openAudioSharingSheet(context),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.music_note_rounded,
                              color: RideLinkTheme.brandOrange,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                audioState.shareWithPack
                                    ? 'Music Sharing · ${audioState.sharedVibeLabel}'
                                    : 'Music Sharing · Duck ${audioState.duckPercent}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: onSurface,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.tune_rounded,
                              size: 18,
                              color: RideLinkTheme.slate,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.outlined(
                            onPressed: () =>
                                viewModel.sendMusicMediaAction('previous'),
                            icon: const Icon(Icons.skip_previous_rounded),
                          ),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 58,
                            height: 58,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                padding: EdgeInsets.zero,
                                shape: const CircleBorder(),
                              ),
                              onPressed: () =>
                                  viewModel.sendMusicMediaAction('play_pause'),
                              child: Icon(
                                audioState.isMusicActive
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 30,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          IconButton.outlined(
                            onPressed: () =>
                                viewModel.sendMusicMediaAction('next'),
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: audioState.shareWithPack,
                        onChanged: (v) => viewModel.togglePackAudioSharing(v),
                        title: const Text(
                          'Pack DJ Mode',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: const Text(
                          'Talk + Music multitasking with auto-ducking',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),

                // Quick Pings Row (Compact, scrollable)
                if (group != null) ...[
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _quickPings
                          .map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                label: Text(p),
                                onPressed: () => viewModel.sendQuickPing(p),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],

                // Connected Crew List
                if (members.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ...members.map((rider) {
                    final avatarColor =
                        RideLinkTheme.avatarColorFor(rider.displayName);
                    final roleSuffix = rider.role == RiderRole.member
                        ? ''
                        : ' · ${rider.role.label}';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: rider.isCurrentUser
                            ? viewModel.cycleSelfRole
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: avatarColor,
                                child: Text(
                                  rider.displayName.characters.first
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${rider.displayName}$roleSuffix',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                        color: onSurface,
                                      ),
                                    ),
                                    Text(
                                      rider.isSpeaking
                                          ? '${rider.intercomBrand} · speaking'
                                          : '${rider.intercomBrand} · ${rider.bikeName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: RideLinkTheme.slate,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (rider.isSpeaking)
                                const SpeakingBars(isActive: true),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openAddMembers(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideLinkTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => AddMembersSheet(viewModel: widget.viewModel),
    );
  }

  void _openAudioSharingSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideLinkTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AudioSharingSheet(viewModel: widget.viewModel),
    );
  }

  Future<void> _openBluetoothWizard(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideLinkTheme.bgDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => BluetoothWizardSheet(viewModel: widget.viewModel),
    );
  }

  Future<void> _showEmergencyCardSheet(BuildContext context) async {
    final repo =
        widget.emergencyCardRepository ?? LocalEmergencyCardRepository();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideLinkTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => EmergencyCardSheet(repository: repo),
    );
  }

  Future<void> _showNetworkModeSheet(BuildContext context) async {
    final viewModel = widget.viewModel;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: RideLinkTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5CFC4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Connection resilience',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Stay connected on mountain passes or patchy highways.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: RideLinkTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              ...NetworkMode.values.map((mode) {
                final selected = viewModel.networkMode == mode;
                final desc = switch (mode) {
                  NetworkMode.auto =>
                    'Switches bitrate automatically as signal changes',
                  NetworkMode.cellular => 'Standard 32 kbps voice over 4G / 5G',
                  NetworkMode.lowBandwidth =>
                    '10 kbps Opus DTX codec for weak 2G / Edge signal',
                  NetworkMode.localMesh =>
                    'Experimental UDP broadcast over Hotspot / Wi-Fi Direct',
                };
                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  tileColor: selected
                      ? RideLinkTheme.accentSoft
                      : Colors.transparent,
                  title: Text(
                    mode.label,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    desc,
                    style: const TextStyle(
                      fontSize: 12,
                      color: RideLinkTheme.textSecondary,
                    ),
                  ),
                  trailing: selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: RideLinkTheme.accentAmber,
                        )
                      : null,
                  onTap: () {
                    viewModel.setNetworkMode(mode);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showGroupDialog(
    BuildContext context, {
    required bool isJoin,
  }) async {
    final viewModel = widget.viewModel;
    final primaryCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: 'You');
    final bikeCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RideLinkTheme.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(isJoin ? 'Join Room (Code or Link)' : 'Create Ride Room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: primaryCtrl,
              decoration: InputDecoration(
                labelText: isJoin
                    ? '6-Char Code or ridelink.app/join/... link'
                    : 'Ride Room Name',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Your Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bikeCtrl,
              decoration: const InputDecoration(
                labelText: 'Your Bike (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final val = primaryCtrl.text.trim();
              if (val.isEmpty) return;
              if (isJoin) {
                await viewModel.joinRideByCode(
                  code: val,
                  riderName: nameCtrl.text.trim(),
                  bikeName: bikeCtrl.text.trim(),
                );
              } else {
                await viewModel.createRideGroup(
                  groupName: val,
                  riderName: nameCtrl.text.trim(),
                  bikeName: bikeCtrl.text.trim(),
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isJoin ? 'Join' : 'Create'),
          ),
        ],
      ),
    );
  }
}

class _ConnectivityTile extends StatelessWidget {
  const _ConnectivityTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 19, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: RideLinkTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: RideLinkTheme.textSecondary,
          ),
        ],
      ),
    );
  }
}
