import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../data/repositories/api_ride_repository.dart';
import '../../../../data/services/emergency_card_repository.dart';
import '../../../../data/services/network_resilience_service.dart';
import '../../../../data/services/sos_service.dart';
import '../../../../domain/models/rider_profile.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../../safety/crash_detection_pill.dart';
import '../../safety/emergency_card_sheet.dart';
import '../models/intercom_prototype_state.dart';
import '../view_models/intercom_view_model.dart';
import 'add_members_sheet.dart';
import 'audio_sharing_sheet.dart';
import 'bluetooth_wizard_sheet.dart';
import 'intercom_sheets.dart';
import 'my_rooms_sheet.dart';

class IntercomView extends StatefulWidget {
  const IntercomView({
    super.key,
    required this.viewModel,
    this.apiRepository,
    this.emergencyCardRepository,
    this.onOpenRideMode,
    this.onTriggerSos,
    this.isCrashDetectionActive = false,
    this.onCrashDetectionChanged,
    this.riderProfile,
    this.onProfileUpdated,
  });

  final IntercomViewModel viewModel;
  final ApiRideRepository? apiRepository;
  final EmergencyCardRepository? emergencyCardRepository;
  final VoidCallback? onOpenRideMode;
  final Future<SosDispatchResult> Function({bool silent, String source})?
      onTriggerSos;
  final bool isCrashDetectionActive;
  final ValueChanged<bool>? onCrashDetectionChanged;
  final RiderProfile? riderProfile;
  final ValueChanged<RiderProfile>? onProfileUpdated;

  @override
  State<IntercomView> createState() => _IntercomViewState();
}

class _IntercomViewState extends State<IntercomView> {
  final _proto = IntercomPrototypeController();
  double _swipeStartX = 0;

  @override
  void dispose() {
    _proto.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1800),
        ),
      );
  }

  void _switchToMode(IntercomMode next) {
    final hasRoom = widget.viewModel.group != null || _proto.rooms.isNotEmpty;
    final ok = _proto.setMode(next, hasActiveRoom: hasRoom);
    if (!ok) {
      _toast('Create or join a room first');
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: Listenable.merge([viewModel, _proto]),
      builder: (context, _) {
        final group = viewModel.group;
        if (group != null &&
            !_proto.rooms.any((r) => r.code == group.code)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _proto.syncExternalRoom(name: group.name, code: group.code);
            }
          });
        }
        final isRide = _proto.mode == IntercomMode.ride;
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark || isRide;
        final bg = isRide ? const Color(0xFF0F0E0C) : theme.scaffoldBackgroundColor;
        final surface =
            isRide ? const Color(0xFF1B1A17) : theme.colorScheme.surface;
        final onSurface =
            isRide ? const Color(0xFFF3F1EA) : theme.colorScheme.onSurface;
        final borderColor = isRide
            ? const Color(0xFF33312C)
            : (isDark ? AlongsideTheme.hairlineDark : AlongsideTheme.hairlineLight);

        return Theme(
          data: isRide ? AlongsideTheme.darkTheme : theme,
          child: Scaffold(
            backgroundColor: bg,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Header: Intercom + Setup | Ride segmented toggle
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Intercom',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              color: onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'My Rooms & Members',
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                            builder: (_) => MyRoomsSheet(
                              viewModel: viewModel,
                              apiRepository: widget.apiRepository,
                              riderName: widget.riderProfile?.name ?? 'Rider',
                              bikeName: widget.riderProfile?.fullBikeName ?? '',
                            ),
                          ),
                          icon: Icon(
                            Icons.groups_2_outlined,
                            color: onSurface,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ModeTabButton(
                                label: 'Setup',
                                selected: !isRide,
                                onTap: () => _switchToMode(IntercomMode.setup),
                              ),
                              _ModeTabButton(
                                label: 'Ride',
                                selected: isRide,
                                onTap: () => _switchToMode(IntercomMode.ride),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Multi-Room Tabs (up to 3 rooms: 1 Live + Standby)
                  if (_proto.rooms.isNotEmpty)
                    SizedBox(
                      height: 46,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                        children: [
                          ...List.generate(_proto.rooms.length, (i) {
                            final r = _proto.rooms[i];
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () {
                                  _proto.switchRoom(i);
                                  _toast('${r.name} is live. Mic muted, tap to unmute');
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: r.isLive
                                          ? AlongsideTheme.successGreen
                                          : borderColor,
                                      width: 2,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: r.isLive
                                              ? AlongsideTheme.successGreen
                                              : AlongsideTheme.slate,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        r.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: onSurface,
                                        ),
                                      ),
                                      if (r.unreadAlerts > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AlongsideTheme.emergencyRed,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '${r.unreadAlerts}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),

                  Expanded(
                    child: isRide
                        ? _buildRideBody(context, surface, onSurface, borderColor)
                        : _buildSetupBody(
                            context, surface, onSurface, borderColor),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSetupBody(
    BuildContext context,
    Color surface,
    Color onSurface,
    Color borderColor,
  ) {
    final viewModel = widget.viewModel;
    final group = viewModel.group;
    final hasRoom = group != null || _proto.liveRoom != null;
    final members = viewModel.members;
    final activeSpeaking = viewModel.isPttPressed || viewModel.isOpenMic;
    final audioLabel = viewModel.selectedHeadset?.name ?? 'Phone / Earbuds';
    final audioState = viewModel.audioSharingState;
    final headsetOk = viewModel.selectedHeadset != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        // 1. Headset & Connection Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _ConnectivityTile(
                      icon: Icons.bluetooth_audio_rounded,
                      label: 'AUDIO ROUTE',
                      value: audioLabel,
                      accent: headsetOk
                          ? AlongsideTheme.successGreen
                          : AlongsideTheme.brandOrange,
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
                      value: hasRoom
                          ? '${viewModel.signalQuality.label} · ${viewModel.bitrateKbps}k'
                          : 'Standby · No room',
                      accent: !hasRoom
                          ? AlongsideTheme.slate
                          : (viewModel.signalQuality == SignalQuality.strong
                              ? AlongsideTheme.successGreen
                              : AlongsideTheme.warningAmber),
                      onTap: () => _showNetworkModeSheet(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 2. Ride Room Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: group == null && _proto.liveRoom == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ride room',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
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
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_proto.liveRoom?.name ?? group?.name ?? 'Room'} · ${_proto.liveRoom?.type.label ?? 'Ride room'}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Code ${_proto.liveRoom?.code ?? group?.code ?? ''} · ${members.length} rider${members.length == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AlongsideTheme.slate,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              if (group != null) {
                                _openAddMembers(context);
                              } else {
                                _toast('Link copied');
                              }
                            },
                            child: Text(
                              group != null ? 'Add / QR' : 'Copy link',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _openRoomsSheet(context),
                            child: const Text('Switch room'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () async {
                          final active = viewModel.group;
                          if (viewModel.isVoiceRoomActive) {
                            await viewModel.toggleVoiceRoom();
                          }
                          if (active != null && widget.apiRepository != null) {
                            await widget.apiRepository!.leaveRoom(active.id);
                          }
                          _proto.leaveLiveRoom();
                          _toast('Left room');
                        },
                        child: const Text('Leave this room'),
                      ),
                    ),
                  ],
                ),
        ),

        // 3. Quick Talk Orb (accessible in Setup & preserved for tests)
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Center(
            child: Column(
              children: [
                BreathingVoiceRing(
                  isActive: hasRoom && viewModel.isVoiceRoomActive,
                  isSpeaking: hasRoom && activeSpeaking,
                  color: !hasRoom
                      ? AlongsideTheme.slate
                      : (activeSpeaking
                          ? AlongsideTheme.brandOrange
                          : AlongsideTheme.successGreen),
                  child: TactileScale(
                    pressedScale: 0.94,
                    onTapDown: () {
                      if (!hasRoom) return;
                      if (viewModel.isVoiceRoomActive) {
                        HapticFeedback.mediumImpact();
                        viewModel.setPttPressed(true);
                      }
                    },
                    onTapUp: () {
                      if (!hasRoom) {
                        _toast('Create or join a room first to talk');
                        return;
                      }
                      if (viewModel.isVoiceRoomActive) {
                        viewModel.setPttPressed(false);
                      } else {
                        viewModel.toggleVoiceRoom();
                      }
                    },
                    onTapCancel: () {
                      if (hasRoom && viewModel.isVoiceRoomActive) {
                        viewModel.setPttPressed(false);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 120,
                      height: 120,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: !hasRoom
                            ? AlongsideTheme.slate
                            : (activeSpeaking
                                ? AlongsideTheme.brandOrange
                                : AlongsideTheme.successGreen),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            !hasRoom
                                ? Icons.mic_off_rounded
                                : (activeSpeaking
                                    ? Icons.graphic_eq_rounded
                                    : Icons.mic_rounded),
                            color: Colors.white,
                            size: 30,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            !hasRoom
                                ? 'JOIN A ROOM'
                                : (activeSpeaking ? 'TALKING' : 'HOLD TO TALK'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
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
        ),

        // 4. My Role Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'My role',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 10),
              _PillSelector<IntercomRole>(
                values: IntercomRole.values,
                selected: _proto.role,
                labelOf: (r) => r.label,
                onSelected: _proto.setRole,
              ),
              const SizedBox(height: 8),
              const Text(
                'Leader can talk over everyone. Sweep rides last and gets straggler alerts.',
                style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
              ),
            ],
          ),
        ),

        // 5. Quick Check Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick check',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 6),
              _CheckStepRow(
                done: headsetOk,
                title: 'Headset',
                subtitle: headsetOk ? 'Connected: $audioLabel' : 'Connect above',
              ),
              _CheckStepRow(
                done: _proto.micTestOk,
                title: 'Mic test',
                subtitle: _proto.micTestOk ? 'Mic ready' : 'Checks mic permission',
                onTest: () async {
                  final status = await Permission.microphone.status;
                  final granted = status.isGranted ||
                      (await Permission.microphone.request()).isGranted;
                  if (!mounted) return;
                  if (!granted) {
                    _toast('Microphone permission is required for intercom.');
                    return;
                  }
                  _proto.markMicTestPassed();
                  _toast('Microphone permission granted (audio loopback test coming soon).');
                },
              ),
              _CheckStepRow(
                done: _proto.networkTestOk,
                title: 'Network test',
                subtitle: _proto.networkTestOk
                    ? 'Online (${viewModel.signalQuality.label})'
                    : 'Checks connection',
                onTest: () {
                  if (viewModel.signalQuality == SignalQuality.offline) {
                    _toast('You appear offline. Check internet connection.');
                    return;
                  }
                  _proto.markNetworkTestPassed();
                  _toast('Connection OK: ${viewModel.signalQuality.label}');
                },
              ),
            ],
          ),
        ),

        // 6. Safety Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Safety',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: onSurface,
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.crashDetection,
                onChanged: _proto.setCrashDetection,
                title: const Text(
                  'Crash detection',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                subtitle: const Text(
                  '30 second countdown, then alerts the pack and your contact',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const Text(
                'Straggler alert (warn when a rider falls behind by)',
                style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
              ),
              const SizedBox(height: 8),
              _PillSelector<String>(
                values: const ['500 m', '1 km', '2 km'],
                selected: _proto.stragglerDistance,
                labelOf: (v) => v,
                onSelected: _proto.setStragglerDistance,
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.quietSos,
                onChanged: _proto.setQuietSos,
                title: const Text(
                  'Quiet SOS',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                subtitle: const Text(
                  'Press volume down 3 times',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _showEmergencyCardSheet(context),
                      child: const Text('Trusted contacts'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _openCrashTest(context),
                      child: const Text('Test crash alert'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 7. Ride Reminders Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ride reminders',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Rest and fuel nudge every',
                style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
              ),
              const SizedBox(height: 8),
              _PillSelector<String>(
                values: const ['1 hr', '2 hrs', '150 km'],
                selected: _proto.reminderInterval,
                labelOf: (v) => v,
                onSelected: _proto.setReminderInterval,
              ),
            ],
          ),
        ),

        // 8. Voice and Music Card
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Voice and music',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: onSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openAudioSharingSheet(context),
                    child: const Text('Advanced'),
                  ),
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: viewModel.isOpenMic || _proto.openMic,
                onChanged: (val) async {
                  _proto.setOpenMic(val);
                  if (val != viewModel.isOpenMic) {
                    await viewModel.toggleOpenMic();
                  }
                },
                title: const Text('Open mic'),
                subtitle: const Text('Talk hands-free. No button to hold.'),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.duckMusic,
                onChanged: (v) {
                  _proto.setDuckMusic(v);
                  viewModel.setAutoDuckMusic(v);
                },
                title: const Text('Lower music when someone talks'),
              ),
              const Text(
                'Music while talking',
                style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
              ),
              const SizedBox(height: 8),
              _PillSelector<MusicDuckLevel>(
                values: MusicDuckLevel.values,
                selected: _proto.duckLevel,
                labelOf: (l) => l.label,
                onSelected: (l) {
                  _proto.setDuckLevel(l);
                  viewModel.setAutoDuckMusic(true, duckPercent: l.percent);
                },
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.windFilter,
                onChanged: _proto.setWindFilter,
                title: const Text('Wind noise filter'),
                subtitle: const Text('Cleans your voice at highway speed'),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.spokenUpdates,
                onChanged: _proto.setSpokenUpdates,
                title: const Text('Spoken updates'),
                subtitle: const Text('Hear who joined, left or has low battery'),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.voiceCommands,
                onChanged: _proto.setVoiceCommands,
                title: const Text('Voice commands'),
                subtitle: const Text('Say Mute, SOS or Next song'),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _proto.navPriority,
                onChanged: _proto.setNavPriority,
                title: const Text('Never lower navigation voice'),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: audioState.shareWithPack,
                onChanged: (v) {
                  if (group == null && _proto.rooms.isEmpty) {
                    _toast('Create or join a room first');
                    return;
                  }
                  viewModel.togglePackAudioSharing(v);
                },
                title: const Text('Share my music with the pack'),
                subtitle: const Text('Pack DJ mode (needs a room)'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRideBody(
    BuildContext context,
    Color surface,
    Color onSurface,
    Color borderColor,
  ) {
    final viewModel = widget.viewModel;
    final members = viewModel.members;
    final audioState = viewModel.audioSharingState;
    final muted = _proto.isMutedInRide;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        // Nav / Alert Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: AlongsideTheme.brandOrange.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            _proto.navBannerText,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),

        // Group | Private Channel Toggle
        _PillSelector<bool>(
          values: const [false, true],
          selected: _proto.isPrivateChannel,
          labelOf: (p) => p ? 'Private' : 'Group',
          onSelected: (p) {
            _proto.setPrivateChannel(p);
            _proto.setBanner(p ? 'Private channel active' : 'Group channel');
          },
        ),
        const SizedBox(height: 12),

        // Riders Strip
        if (members.isNotEmpty)
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: members.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, idx) {
                final r = members[idx];
                final lowBat = r.batteryPercent < 20;
                return SizedBox(
                  width: 72,
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF33312C),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: r.isSpeaking
                                ? AlongsideTheme.successGreen
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: Text(
                          r.displayName.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFF3F1EA),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFF3F1EA),
                        ),
                      ),
                      Text(
                        '${r.batteryPercent}%${lowBat ? ' low' : ''}',
                        style: TextStyle(
                          fontSize: 11,
                          color: lowBat
                              ? const Color(0xFFFF6B5E)
                              : const Color(0xFFA9A69D),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

        // Giant Swipeable Mic Orb
        Center(
          child: GestureDetector(
            onHorizontalDragStart: (d) =>
                _swipeStartX = d.localPosition.dx,
            onHorizontalDragEnd: (d) {
              final dx = d.velocity.pixelsPerSecond.dx;
              if (dx.abs() > 200 && _proto.rooms.length > 1) {
                final cur = _proto.rooms.indexWhere((r) => r.isLive);
                final next = dx < 0
                    ? (cur + 1) % _proto.rooms.length
                    : (cur - 1 + _proto.rooms.length) % _proto.rooms.length;
                _proto.switchRoom(next);
                _toast(
                  '${_proto.rooms[next].name} is live. Mic muted, tap to unmute',
                );
              } else if (_swipeStartX != 0) {
                _swipeStartX = 0;
              }
            },
            onTap: () {
              final nextMuted = !muted;
              _proto.setMutedInRide(nextMuted);
              viewModel.setPttPressed(!nextMuted);
            },
            child: Container(
              width: 168,
              height: 168,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: muted
                    ? const Color(0xFF55524A)
                    : AlongsideTheme.successGreen,
                boxShadow: [
                  BoxShadow(
                    color: (muted
                            ? const Color(0xFF55524A)
                            : AlongsideTheme.successGreen)
                        .withValues(alpha: 0.28),
                    blurRadius: 24,
                    spreadRadius: 8,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    muted ? 'Muted' : 'Mic live',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    muted ? 'Tap to unmute' : 'Tap to mute',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Text(
          muted ? 'Others cannot hear you' : 'Open mic on',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Color(0xFFA9A69D)),
        ),
        const SizedBox(height: 2),
        const Text(
          'Swipe the mic left or right to switch room',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Color(0xFFA9A69D)),
        ),
        const SizedBox(height: 14),

        // Mini Ride Playlist Bar
        _ProtoCard(
          color: surface,
          borderColor: borderColor,
          child: Row(
            children: [
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AlongsideTheme.brandOrange,
                ),
                onPressed: () => viewModel.sendMusicMediaAction('previous'),
                icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AlongsideTheme.brandOrange,
                ),
                onPressed: () => viewModel.sendMusicMediaAction('play_pause'),
                icon: Icon(
                  audioState.isMusicActive
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AlongsideTheme.brandOrange,
                ),
                onPressed: () => viewModel.sendMusicMediaAction('next'),
                icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ride playlist',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      audioState.isMusicActive
                          ? 'Playing · low when talking'
                          : 'Paused',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFA9A69D),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 2-Column Quick Grid
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.6,
          children: [
            _RideGridButton(
              label: 'Fuel stop',
              onTap: () {
                viewModel.sendQuickPing('Fuel stop');
                _proto.setBanner('Fuel stop sent to the pack');
                _toast('Fuel stop sent');
              },
            ),
            _RideGridButton(
              label: 'Breakdown',
              onTap: () {
                viewModel.sendQuickPing('Breakdown');
                _proto.setBanner('Breakdown sent to the pack');
                _toast('Breakdown sent');
              },
            ),
            _RideGridButton(
              label: 'Slow down',
              onTap: () {
                viewModel.sendQuickPing('Slow down');
                _proto.setBanner('Slow down sent to the pack');
                _toast('Slow down sent');
              },
            ),
            _RideGridButton(
              label: 'Police ahead',
              onTap: () {
                viewModel.sendQuickPing('Police ahead');
                _proto.setBanner('Police ahead sent to the pack');
                _toast('Police ahead sent');
              },
            ),
            _RideGridButton(
              label: 'Priority talk',
              active: _proto.priorityTalk,
              onTap: () {
                if (!_proto.togglePriorityTalk()) {
                  _toast('Only the leader can use priority talk');
                } else {
                  _toast(
                    _proto.priorityTalk
                        ? 'Priority talk ON'
                        : 'Priority talk OFF',
                  );
                }
              },
            ),
            _RideGridButton(
              label: 'Voice note',
              onTap: () => _toast('Voice notes are coming soon.'),
            ),
            _RideGridButton(
              label: 'Split fuel cost',
              onTap: () => _toast('Open Expenses tab to split fuel cost'),
            ),
            _RideGridButton(
              label: 'Share route',
              onTap: () => _toast('Route sharing is coming soon.'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _RideGridButton(
          label: 'Switch room',
          onTap: () => _openRoomsSheet(context),
        ),
        const SizedBox(height: 12),

        // Crash Detection Status Pill (Decision 3)
        if (widget.onCrashDetectionChanged != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: CrashDetectionPill(
              isActive: widget.isCrashDetectionActive,
              onChanged: widget.onCrashDetectionChanged!,
            ),
          ),
          const SizedBox(height: 10),
        ],

        // SOS + End Ride Row
        Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 60,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB91C1C),
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Trigger SOS Alert?'),
                        content: const Text(
                          'This runs the shared SOS flow: alerts your room relay, emails saved contacts (if configured), and opens the SMS composer fallback.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFB91C1C),
                            ),
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Send SOS'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      if (widget.onTriggerSos != null) {
                        final res = await widget.onTriggerSos!(
                          silent: false,
                          source: 'intercom',
                        );
                        if (context.mounted) {
                          await showDialog<void>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('SOS Dispatch Status'),
                              content: Text(res.summary),
                              actions: [
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        }
                      } else {
                        viewModel.sendQuickPing('SOS');
                        _toast('SOS ping sent to local room only (shared SOS not wired).');
                      }
                    }
                  },
                  child: const Text(
                    'SOS',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 60,
                child: OutlinedButton(
                  onPressed: () => _openRideSummary(context),
                  child: const Text('End ride'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Data this ride: ${_proto.dataUsedMb.toStringAsFixed(1)} MB',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFFA9A69D)),
        ),
      ],
    );
  }

  void _openRoomsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RoomsSwitcherSheet(
        rooms: _proto.rooms,
        onSwitch: (i) {
          _proto.switchRoom(i);
          _toast('${_proto.rooms[i].name} is live. Mic muted, tap to unmute');
        },
        onAddRoom: () => _showGroupDialog(context, isJoin: false),
      ),
    );
  }

  void _openCrashTest(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PrototypeCrashCountdownSheet(
        onEscalate: () => _toast('Alert sent to pack and contact'),
        onCancel: () => _toast('Alert cancelled'),
      ),
    );
  }

  void _openRideSummary(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PrototypeRideSummarySheet(
        dataUsedMb: _proto.dataUsedMb,
        onShare: () => _toast('Recap shared'),
        onDone: () {
          _proto.setMode(IntercomMode.setup, hasActiveRoom: false);
          _proto.leaveLiveRoom();
        },
      ),
    );
  }

  Future<void> _openAddMembers(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
              const Text(
                'Connection resilience',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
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
                  title: Text(
                    mode.label,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(desc, style: const TextStyle(fontSize: 12)),
                  trailing: selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AlongsideTheme.brandOrange,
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
    final nameCtrl = TextEditingController(
      text: widget.riderProfile?.name ?? 'Rider',
    );
    final bikeCtrl = TextEditingController(
      text: widget.riderProfile?.fullBikeName ?? '',
    );
    IntercomRoomType roomType = IntercomRoomType.rideRoom;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isJoin ? 'Join a room' : 'Create ride room'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isJoin) ...[
                _PillSelector<IntercomRoomType>(
                  values: IntercomRoomType.values,
                  selected: roomType,
                  labelOf: (t) => t.label,
                  onSelected: (t) => setDialogState(() => roomType = t),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: primaryCtrl,
                decoration: InputDecoration(
                  labelText: isJoin
                      ? '6-Character Room Code'
                      : 'Room name, e.g. Sunday Nandi ride',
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
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AlongsideTheme.brandOrange : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AlongsideTheme.slate,
          ),
        ),
      ),
    );
  }
}

class _ProtoCard extends StatelessWidget {
  const _ProtoCard({
    required this.color,
    required this.borderColor,
    required this.child,
  });

  final Color color;
  final Color borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }
}

class _PillSelector<T> extends StatelessWidget {
  const _PillSelector({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: values.map((v) {
        final isOn = v == selected;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onSelected(v),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isOn
                      ? AlongsideTheme.brandOrange.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isOn
                        ? AlongsideTheme.brandOrange
                        : Theme.of(context).dividerColor,
                    width: 2,
                  ),
                ),
                child: Text(
                  labelOf(v),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: isOn
                        ? AlongsideTheme.brandOrange
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CheckStepRow extends StatelessWidget {
  const _CheckStepRow({
    required this.done,
    required this.title,
    required this.subtitle,
    this.onTest,
  });

  final bool done;
  final String title;
  final String subtitle;
  final VoidCallback? onTest;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AlongsideTheme.successGreen : Colors.transparent,
              border: Border.all(
                color: done
                    ? AlongsideTheme.successGreen
                    : Theme.of(context).dividerColor,
                width: 2,
              ),
            ),
            child: done
                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AlongsideTheme.slate,
                  ),
                ),
              ],
            ),
          ),
          if (onTest != null)
            OutlinedButton(
              onPressed: onTest,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(68, 40),
              ),
              child: const Text('Test'),
            ),
        ],
      ),
    );
  }
}

class _RideGridButton extends StatelessWidget {
  const _RideGridButton({
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xFF1B1A17),
        foregroundColor: active ? AlongsideTheme.brandOrange : const Color(0xFFF3F1EA),
        side: BorderSide(
          color: active ? AlongsideTheme.brandOrange : const Color(0xFF33312C),
          width: 2,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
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
                    color: AlongsideTheme.slate,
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
            color: AlongsideTheme.slate,
          ),
        ],
      ),
    );
  }
}
