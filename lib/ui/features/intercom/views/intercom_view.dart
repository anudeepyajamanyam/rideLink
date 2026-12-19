import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../data/services/bike_catalog_service.dart';
import '../../../../data/services/emergency_card_repository.dart';
import '../../../../data/services/network_resilience_service.dart';
import '../../../../domain/models/rider.dart';
import '../../../../domain/models/rider_profile.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../../onboarding/rider_profile_sheet.dart';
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

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Wave-style Top Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group?.name ?? 'RideLink',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.7,
                                  color: RideLinkTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                group != null
                                    ? 'Channel ${group.code} · ${members.length} rider${members.length == 1 ? '' : 's'} connected'
                                    : 'Wave-style cross-brand rider intercom',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: RideLinkTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (widget.onOpenRideMode != null) ...[
                          TactileScale(
                            onTap: () => _openRiderProfileSheet(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: RideLinkTheme.cardDark,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: RideLinkTheme.softShadow,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.two_wheeler_rounded,
                                    size: 15,
                                    color: RideLinkTheme.accentAmber,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    widget.riderProfile?.bikeModel.isNotEmpty == true
                                        ? widget.riderProfile!.bikeModel
                                        : 'My Bike',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          TactileScale(
                            onTap: widget.onOpenRideMode,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: RideLinkTheme.cardDark,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: RideLinkTheme.softShadow,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.speed_rounded,
                                    size: 15,
                                    color: RideLinkTheme.accentAmber,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Ride Mode',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        TactileScale(
                          onTap: () => _showEmergencyCardSheet(context),
                          child: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: RideLinkTheme.cardDark,
                              shape: BoxShape.circle,
                              boxShadow: RideLinkTheme.softShadow,
                            ),
                            child: const Icon(
                              Icons.medical_information_outlined,
                              size: 18,
                              color: RideLinkTheme.accentRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Wave Connectivity & Audio Dashboard Card
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RideLinkTheme.cardDark,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: RideLinkTheme.softShadow,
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
                                      ? RideLinkTheme.accentGreen
                                      : RideLinkTheme.accentAmber,
                                  onTap: () => _openBluetoothWizard(context),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 38,
                                color: RideLinkTheme.hairline,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              Expanded(
                                child: _ConnectivityTile(
                                  icon: Icons.signal_cellular_alt_rounded,
                                  label: 'NETWORK',
                                  value:
                                      '${viewModel.signalQuality.label} · ${viewModel.bitrateKbps}k',
                                  accent: viewModel.signalQuality ==
                                          SignalQuality.strong
                                      ? RideLinkTheme.accentGreen
                                      : RideLinkTheme.accentWarn,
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
                                        size: 18),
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
                                        ? (viewModel.isOpenMic
                                            ? 'Mic ON'
                                            : 'Muted')
                                        : 'Connect',
                                  ),
                                ),
                              ],
                            ),
                          const Divider(height: 20),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _openAudioSharingSheet(context),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.music_note_rounded,
                                    size: 19,
                                    color: viewModel.audioSharingState.shareWithPack
                                        ? RideLinkTheme.accentGreen
                                        : RideLinkTheme.accentAmber,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'AUDIO & MUSIC SHARE',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.8,
                                            color: RideLinkTheme.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          viewModel.audioSharingState.shareWithPack
                                              ? 'Pack DJ ON · ${viewModel.audioSharingState.sharedVibeLabel}'
                                              : viewModel.audioSharingState
                                                      .multitaskingEnabled
                                                  ? 'Talk + Music · Duck ${viewModel.audioSharingState.duckPercent}%'
                                                  : 'Audio Multitasking Off',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: RideLinkTheme.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Play / Pause Music',
                                    onPressed: () => viewModel
                                        .sendMusicMediaAction('play_pause'),
                                    icon: Icon(
                                      viewModel.audioSharingState.isMusicActive
                                          ? Icons.pause_circle_filled_rounded
                                          : Icons.play_circle_filled_rounded,
                                      color: RideLinkTheme.accentAmber,
                                      size: 26,
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: RideLinkTheme.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Centerpiece Wave Voice Orb
                SliverToBoxAdapter(
                  child: SmoothReveal(
                    delay: const Duration(milliseconds: 40),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      child: Center(
                        child: BreathingVoiceRing(
                          isActive: viewModel.isVoiceRoomActive,
                          isSpeaking: activeSpeaking,
                          color: RideLinkTheme.accentAmber,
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
                              width: 148,
                              height: 148,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: viewModel.isPttPressed
                                    ? const Color(0xFFB83B0E)
                                    : RideLinkTheme.accentAmber,
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x33D94A16),
                                    blurRadius: 24,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    viewModel.isPttPressed
                                        ? Icons.graphic_eq_rounded
                                        : Icons.mic_rounded,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    viewModel.isPttPressed
                                        ? 'TALKING'
                                        : 'HOLD TO TALK',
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
                      ),
                    ),
                  ),
                ),

                // Quick-Ping White Pill Row
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: _quickPings
                            .map(
                              (ping) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: TactileScale(
                                  onTap: () => viewModel.sendQuickPing(ping),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: RideLinkTheme.cardDark,
                                      borderRadius: BorderRadius.circular(24),
                                      boxShadow: RideLinkTheme.softShadow,
                                    ),
                                    child: Text(
                                      ping,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: RideLinkTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ),

                if (viewModel.recentPings.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: RideLinkTheme.accentSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.bolt_rounded,
                              size: 16,
                              color: RideLinkTheme.accentAmber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${viewModel.recentPings.first.senderName}: ${viewModel.recentPings.first.text}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: RideLinkTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Rider Cards (or Wave-style quick start steps when empty)
                if (members.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 110),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: RideLinkTheme.cardDark,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: RideLinkTheme.softShadow,
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ready to ride in 3 steps',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '1. Tap AUDIO ROUTE above to pair or select your helmet intercom.\n'
                              '2. Tap Create Room (or Join Code / Link) to start your channel.\n'
                              '3. Tap Add Members / QR to invite riders across any intercom brand.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: RideLinkTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                    sliver: SliverList.separated(
                      itemCount: members.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final rider = members[idx];
                        final avatarColor =
                            RideLinkTheme.avatarColorFor(rider.displayName);
                        final roleSuffix = rider.role == RiderRole.member
                            ? ''
                            : ' · ${rider.role.label}';
                        return SmoothReveal(
                          delay: Duration(milliseconds: 60 + (idx * 40)),
                          child: GestureDetector(
                            onTap: rider.isCurrentUser
                                ? viewModel.cycleSelfRole
                                : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: RideLinkTheme.cardDark,
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: RideLinkTheme.softShadow,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: avatarColor,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      rider.displayName.characters.first
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${rider.displayName}$roleSuffix',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                            color: RideLinkTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          rider.isSpeaking
                                              ? '${rider.intercomBrand} · speaking'
                                              : '${rider.intercomBrand} · ${rider.bikeName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: RideLinkTheme.textSecondary,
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
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openRiderProfileSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideLinkTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => RiderProfileSheet(
        initialProfile: widget.riderProfile ?? const RiderProfile(),
        bikeCatalogService: OpenSourceBikeCatalogService(),
        onSaved: (profile) => widget.onProfileUpdated?.call(profile),
      ),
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
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: RideLinkTheme.textPrimary,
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
