import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../data/services/emergency_card_repository.dart';
import '../../../../data/services/network_resilience_service.dart';
import '../../../../domain/models/rider.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../../safety/emergency_card_sheet.dart';
import '../view_models/intercom_view_model.dart';

class IntercomView extends StatefulWidget {
  const IntercomView({
    super.key,
    required this.viewModel,
    this.emergencyCardRepository,
  });

  final IntercomViewModel viewModel;
  final EmergencyCardRepository? emergencyCardRepository;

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

  bool _useInAppRoom = false;

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final group = viewModel.group;
        final members = viewModel.members;
        final activeSpeaking = viewModel.isPttPressed || viewModel.isOpenMic;
        final activeIntercom =
            viewModel.selectedHeadset?.name ?? 'Cardo Packtalk Edge';

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group?.name ?? 'Nandi Hills Sunday Run',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  color: RideLinkTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    group != null
                                        ? 'Room ${group.code} · ${members.length} riders'
                                        : 'No room yet · tap to start',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: RideLinkTheme.textSecondary,
                                    ),
                                  ),
                                  if (!viewModel.isFirebaseBacked)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: RideLinkTheme.surfaceElevated,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'Demo Mode',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: RideLinkTheme.textSecondary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        TactileScale(
                          onTap: () => _showEmergencyCardSheet(context),
                          child: Container(
                            padding: const EdgeInsets.all(8),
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
                        const SizedBox(width: 6),
                        SignalPill(
                          quality: viewModel.signalQuality,
                          bitrateKbps: viewModel.bitrateKbps,
                          onTap: () => _showNetworkModeSheet(context),
                        ),
                      ],
                    ),
                  ),
                ),

                // Segmented Switcher: [ Cardo Packtalk Edge | In-app room ]
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: RideLinkTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (!_useInAppRoom) {
                                  _showConnectAudioSheet(context);
                                } else {
                                  setState(() => _useInAppRoom = false);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                decoration: BoxDecoration(
                                  color: !_useInAppRoom
                                      ? RideLinkTheme.cardDark
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: !_useInAppRoom
                                      ? RideLinkTheme.softShadow
                                      : null,
                                ),
                                child: Text(
                                  activeIntercom,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: !_useInAppRoom
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: !_useInAppRoom
                                        ? RideLinkTheme.textPrimary
                                        : RideLinkTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (_useInAppRoom) {
                                  _showConnectAudioSheet(context);
                                } else {
                                  setState(() => _useInAppRoom = true);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _useInAppRoom
                                      ? RideLinkTheme.cardDark
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: _useInAppRoom
                                      ? RideLinkTheme.softShadow
                                      : null,
                                ),
                                child: Text(
                                  'In-app room',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: _useInAppRoom
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: _useInAppRoom
                                        ? RideLinkTheme.textPrimary
                                        : RideLinkTheme.textSecondary,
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

                // Centerpiece Huge Burnt-Orange Hold-to-Talk Orb
                SliverToBoxAdapter(
                  child: SmoothReveal(
                    delay: const Duration(milliseconds: 40),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 18, bottom: 12),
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
                              width: 158,
                              height: 158,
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
                              child: Text(
                                viewModel.isPttPressed
                                    ? 'TALKING'
                                    : (viewModel.isVoiceRoomActive
                                        ? 'HOLD TO TALK'
                                        : 'HOLD TO TALK'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: Colors.white,
                                ),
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
                    padding: const EdgeInsets.only(bottom: 16),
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
                                      vertical: 10,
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

                // Optional recent ping confirmation banner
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
                            if (viewModel.recentPings.first.viaMesh)
                              const Text(
                                'MESH',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: RideLinkTheme.accentAmber,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Rider Cards (matching Intercom.png colored circles + live waveform)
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                            : '${rider.intercomBrand} · ${rider.batteryPercent}%',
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

  /// "Connect audio" sheet matching `Connect audio + rooms.png`.
  Future<void> _showConnectAudioSheet(BuildContext context) async {
    final viewModel = widget.viewModel;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideLinkTheme.bgDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: viewModel,
        builder: (ctx, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5CFC4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Connect audio',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Any brand, one place. No intercom? Use a room.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: RideLinkTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: RideLinkTheme.accentAmber,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                      ),
                      onPressed: viewModel.isScanning
                          ? null
                          : viewModel.scanForIntercoms,
                      child: Text(viewModel.isScanning ? 'Scanning' : 'Scan'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // "No intercom? Ride with a room" warm peach card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: RideLinkTheme.accentSoft,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'No intercom? Ride with a room',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: RideLinkTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Talk through your phone and any earbuds. Riders join with a code.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: RideLinkTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showGroupDialog(context, isJoin: false);
                              },
                              child: const Text('Create room'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                              ),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showGroupDialog(context, isJoin: true);
                              },
                              icon: const Icon(Icons.qr_code_rounded, size: 16),
                              label: const Text('Join code'),
                            ),
                          ),
                        ],
                      ),
                      if (viewModel.group != null) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              viewModel.shareCurrentRideLink();
                            },
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: Text(
                              'Share ride invite (${viewModel.group!.code})',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                const Text(
                  'NEARBY INTERCOMS',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: RideLinkTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: viewModel.headsets.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (_, idx) {
                      final device = viewModel.headsets[idx];
                      final isActive =
                          viewModel.selectedHeadset?.id == device.id &&
                              device.isConnected;
                      final avatarColor =
                          RideLinkTheme.avatarColorFor(device.brandHint);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: RideLinkTheme.cardDark,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: RideLinkTheme.softShadow,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? const Color(0xFF17181C)
                                    : avatarColor,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                device.brandHint.characters.first.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    device.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${device.type}${device.batteryPercent != null ? ' · ${device.batteryPercent}%' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: RideLinkTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TactileScale(
                              onTap: () async {
                                await viewModel.selectHeadset(device);
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? RideLinkTheme.accentGreenSoft
                                      : RideLinkTheme.accentAmber,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Text(
                                  isActive ? 'Connected' : 'Connect',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: isActive
                                        ? RideLinkTheme.accentGreen
                                        : Colors.white,
                                  ),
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
          ),
        ),
      ),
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
                    'Offline UDP broadcast over Hotspot / Wi-Fi Direct',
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
    final bikeCtrl = TextEditingController(text: 'Triumph Tiger 900');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RideLinkTheme.cardDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(isJoin ? 'Join with code' : 'Create room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: primaryCtrl,
              textCapitalization: isJoin
                  ? TextCapitalization.characters
                  : TextCapitalization.words,
              decoration: InputDecoration(
                labelText:
                    isJoin ? '6-Char Room Code (e.g. NANDI6)' : 'Ride name',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Your rider name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bikeCtrl,
              decoration: const InputDecoration(labelText: 'Your bike'),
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
