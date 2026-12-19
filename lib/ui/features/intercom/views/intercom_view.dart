import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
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
            viewModel.selectedHeadset?.name ?? 'Connect Bluetooth';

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
                                group?.name ?? 'RideLink Intercom',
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
                              Text(
                                group != null
                                    ? 'Room ${group.code} · ${members.length} rider${members.length == 1 ? '' : 's'}'
                                    : 'Create a room or join with code / link',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: RideLinkTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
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

                // Room Action Banner (Always clear: Create / Join / QR Invite)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RideLinkTheme.cardDark,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: RideLinkTheme.softShadow,
                      ),
                      child: group == null
                          ? Row(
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
                                    icon: const Icon(Icons.qr_code_scanner_rounded,
                                        size: 18),
                                    label: const Text('Join Code / Link'),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Room Code: ${group.code}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const Text(
                                        'Share QR or link so riders can join',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: RideLinkTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TactileScale(
                                  onTap: () => _showRoomQrSheet(context, group.name, group.code),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: RideLinkTheme.accentSoft,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.qr_code_2_rounded,
                                          size: 17,
                                          color: RideLinkTheme.accentAmber,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'QR / Invite',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: RideLinkTheme.accentAmber,
                                          ),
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

                // Segmented Switcher: [ Bluetooth / Intercom | In-app room ]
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
                                setState(() => _useInAppRoom = false);
                                _showConnectAudioSheet(context);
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
                                setState(() => _useInAppRoom = true);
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
                                  'Phone / Earbuds',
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
                      padding: const EdgeInsets.only(top: 14, bottom: 10),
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
                              width: 152,
                              height: 152,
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

                // Rider Cards (or clear guidance when no room yet)
                if (members.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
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
                              'How to connect your intercom',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '1. Pair your Cardo, Sena, FreedConn, or earbuds in Android Bluetooth.\n'
                              '2. Tap "Connect Bluetooth" above to Scan & select your headset.\n'
                              '3. Tap "Create Room" and share the QR code or link with your group.',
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

  Future<void> _showRoomQrSheet(
    BuildContext context,
    String rideName,
    String code,
  ) async {
    final joinUrl = 'https://ridelink.app/join/$code';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: RideLinkTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5CFC4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Invite Riders · $rideName',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Room Code: $code',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RideLinkTheme.accentAmber,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: RideLinkTheme.hairline),
                ),
                child: QrImageView(
                  data: joinUrl,
                  size: 176,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              SelectableText(
                joinUrl,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: RideLinkTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied room code $code')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text('Copy Code'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.viewModel.shareCurrentRideLink();
                      },
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('Share Link'),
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
                            'Connect Bluetooth / Intercom',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Pair your Cardo, Sena, FreedConn, or earbuds in Android Bluetooth, then tap Scan.',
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
                      onPressed: viewModel.isScanning
                          ? null
                          : viewModel.scanForIntercoms,
                      child: Text(viewModel.isScanning ? 'Scanning' : 'Scan'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                    ),
                    onPressed: viewModel.openSystemBluetoothSettings,
                    icon: const Icon(Icons.bluetooth_rounded, size: 18),
                    label: const Text('Open Android Bluetooth Settings'),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'PAIRED & NEARBY DEVICES',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: RideLinkTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                if (viewModel.headsets.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: RideLinkTheme.cardDark,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Text(
                      'No Bluetooth headset detected yet. Pair your helmet intercom in Android Bluetooth Settings, then tap Scan.',
                      style: TextStyle(
                        fontSize: 13,
                        color: RideLinkTheme.textSecondary,
                      ),
                    ),
                  )
                else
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
                                  device.brandHint.characters.first
                                      .toUpperCase(),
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
                                      '${device.brandHint} · ${device.type}',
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
