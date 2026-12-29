import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../data/services/check_in_service.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/safety_moderation_service.dart';
import '../../../data/services/trip_share_service.dart';
import '../../../domain/models/rider.dart';
import '../../core/theme.dart';
import 'safety_centre_sheet.dart';

class SafetyPrivacySheet extends StatefulWidget {
  const SafetyPrivacySheet({
    super.key,
    required this.tripShareService,
    required this.checkInService,
    required this.moderationService,
    required this.emergencyCardRepository,
    required this.members,
    required this.currentLat,
    required this.currentLng,
    required this.onSilentLeave,
    required this.onDeleteAllData,
  });

  final TripShareService tripShareService;
  final CheckInService checkInService;
  final SafetyModerationService moderationService;
  final EmergencyCardRepository emergencyCardRepository;
  final List<Rider> members;
  final double currentLat;
  final double currentLng;
  final VoidCallback onSilentLeave;
  final Future<void> Function() onDeleteAllData;

  @override
  State<SafetyPrivacySheet> createState() => _SafetyPrivacySheetState();
}

class _SafetyPrivacySheetState extends State<SafetyPrivacySheet> {
  final _destCtrl = TextEditingController(text: 'Home / Destination');
  static const _deviceChannel = MethodChannel('app.alongside.mobile/audio');
  String? _shareError;
  bool _shareBusy = false;

  Future<int> _readBatteryPercent() async {
    try {
      final level = await _deviceChannel.invokeMethod<int>('getBatteryLevel');
      if (level != null && level >= 0 && level <= 100) return level;
    } catch (_) {}
    return 0;
  }

  @override
  void dispose() {
    _destCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.moderationService,
      builder: (context, _) {
        final session = widget.tripShareService.activeSession;
        final checkIn = widget.checkInService.state;
        final mod = widget.moderationService;
        final peers = widget.members.where((m) => !m.isCurrentUser).toList();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: SingleChildScrollView(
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
                    'Safety & Privacy Pack',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Live trip-share, check-in timers, buddy alerts, and DPDP privacy controls.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AlongsideTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 1. Live Trip-Share Link
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AlongsideTheme.bgDark,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Live Trip-Share Link',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          session != null && session.isActive
                              ? session.shareUrl
                              : (widget.tripShareService is UnavailableTripShareService
                                  ? 'Unavailable until TRIP_SHARE_URL is configured on this build.'
                                  : 'Auto-expires when your ride ends. No app needed to view.'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AlongsideTheme.textSecondary,
                          ),
                        ),
                        if (_shareError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _shareError!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB91C1C),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: _shareBusy ||
                                        widget.tripShareService
                                            is UnavailableTripShareService
                                    ? null
                                    : () async {
                                        setState(() {
                                          _shareBusy = true;
                                          _shareError = null;
                                        });
                                        try {
                                          if (session != null &&
                                              session.isActive) {
                                            await widget.tripShareService
                                                .stopTripShare();
                                          } else {
                                            final battery =
                                                await _readBatteryPercent();
                                            final created = await widget
                                                .tripShareService
                                                .startTripShare(
                                              riderName: widget.members
                                                      .where((m) =>
                                                          m.isCurrentUser)
                                                      .firstOrNull
                                                      ?.displayName ??
                                                  'Traveler',
                                              lat: widget.currentLat,
                                              lng: widget.currentLng,
                                              batteryPercent: battery,
                                            );
                                            try {
                                              await Share.share(
                                                'Track my Alongside trip live: ${created.shareUrl}',
                                              );
                                            } catch (_) {}
                                          }
                                        } catch (e) {
                                          if (mounted) {
                                            setState(() {
                                              _shareError = e.toString();
                                            });
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(() => _shareBusy = false);
                                          }
                                        }
                                      },
                                child: Text(
                                  widget.tripShareService
                                          is UnavailableTripShareService
                                      ? 'Trip Share Unavailable'
                                      : (session != null && session.isActive
                                          ? 'Stop Sharing'
                                          : 'Start Trip Share'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Check-In Timer
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AlongsideTheme.bgDark,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Safety Check-In Timer',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _destCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Destination label',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  if (checkIn != null && checkIn.isActive) {
                                    widget.checkInService.markArrivedSafe();
                                  } else {
                                    final card = await widget
                                        .emergencyCardRepository
                                        .loadCard();
                                    widget.checkInService.startCheckIn(
                                      deadline: DateTime.now()
                                          .add(const Duration(hours: 2)),
                                      destinationLabel: _destCtrl.text.trim(),
                                      riderName: 'You',
                                      lat: widget.currentLat,
                                      lng: widget.currentLng,
                                      card: card,
                                    );
                                  }
                                  if (mounted) setState(() {});
                                },
                                child: Text(
                                  checkIn != null && checkIn.isActive
                                      ? 'Mark Arrived Safe'
                                      : 'Check-In (+2 hrs)',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3. Buddy Pairing
                  if (peers.isNotEmpty)
                    DropdownButtonFormField<String?>(
                      initialValue: mod.buddyUid,
                      decoration: const InputDecoration(
                        labelText: 'Assigned Safety Buddy',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('No buddy assigned'),
                        ),
                        ...peers.map(
                          (p) => DropdownMenuItem<String?>(
                            value: p.uid,
                            child: Text(p.displayName),
                          ),
                        ),
                      ],
                      onChanged: mod.assignBuddy,
                    ),
                  const SizedBox(height: 10),

                  // 4. Women-Only Verification (no gov ID stored)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: mod.isVerifiedWoman,
                    activeThumbColor: AlongsideTheme.accentAmber,
                    title: const Text(
                      'Women-only room verification',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Phone OTP / community vouching (no government ID stored)',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    onChanged: (v) {
                      if (v) mod.verifyWomanRider(method: 'community_vouch');
                    },
                  ),

                  // 5. Privacy Toggle
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: mod.hideFromRiderList,
                    activeThumbColor: AlongsideTheme.accentAmber,
                    title: const Text(
                      'Hide me from public rider lists',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    onChanged: mod.setHideFromRiderList,
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            widget.onSilentLeave();
                          },
                          child: const Text('Leave Ride Silently'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AlongsideTheme.accentRed,
                            side: const BorderSide(
                              color: AlongsideTheme.accentRed,
                            ),
                          ),
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete Account & Data?'),
                                content: const Text(
                                  'This permanently deletes your account on the server and wipes all local encrypted cards, garage records, and SOS audio clips.',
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
                                    child: const Text('Delete Permanently'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm != true) return;
                            try {
                              await widget.onDeleteAllData();
                              if (context.mounted) Navigator.pop(context);
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('$e')),
                                );
                              }
                            }
                          },
                          child: const Text('Delete My Data'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
