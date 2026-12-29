import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/services/check_in_service.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/safety_moderation_service.dart';
import '../../../data/services/silent_sos_audio_service.dart';
import '../../../data/services/sos_service.dart';
import '../../../data/services/trip_share_service.dart';
import '../../../domain/models/rider.dart';
import '../../core/theme.dart';
import 'emergency_card_sheet.dart';
import 'safety_privacy_sheet.dart';

/// Honest non-demo fallback when TRIP_SHARE_URL is not configured.
/// Never fabricates a working share URL.
class UnavailableTripShareService implements TripShareService {
  @override
  TripShareSession? get activeSession => null;

  @override
  Future<TripShareSession> startTripShare({
    required String riderName,
    required double lat,
    required double lng,
    required int batteryPercent,
    Duration ttl = const Duration(hours: 6),
  }) async {
    throw StateError(
      'Live Trip-Share is unavailable until TRIP_SHARE_URL is configured.',
    );
  }

  @override
  Future<void> updateTripShare({
    required double lat,
    required double lng,
    required int batteryPercent,
    required int etaMinutes,
  }) async {}

  @override
  Future<void> stopTripShare() async {}
}

class SafetyCentreSheet extends StatefulWidget {
  const SafetyCentreSheet({
    super.key,
    required this.emergencyCardRepository,
    required this.members,
    required this.currentLat,
    required this.currentLng,
    required this.onTriggerSos,
    required this.onSilentLeave,
    required this.onDeleteAllData,
    this.useDemo = false,
    this.allowNativeSms = false,
    this.enableSilentSosAudio = false,
    this.tripShareService,
    this.checkInService,
    this.silentSosAudioService,
  });

  final EmergencyCardRepository emergencyCardRepository;
  final List<Rider> members;
  final double currentLat;
  final double currentLng;
  final VoidCallback onTriggerSos;
  final VoidCallback onSilentLeave;
  final Future<void> Function() onDeleteAllData;
  final bool useDemo;
  final bool allowNativeSms;
  final bool enableSilentSosAudio;
  final TripShareService? tripShareService;
  final CheckInService? checkInService;
  final SilentSosAudioService? silentSosAudioService;

  @override
  State<SafetyCentreSheet> createState() => _SafetyCentreSheetState();
}

class _SafetyCentreSheetState extends State<SafetyCentreSheet> {
  late final TripShareService _tripShare = widget.tripShareService ??
      (widget.useDemo ? DemoTripShareService() : UnavailableTripShareService());
  late final CheckInService _checkIn = widget.checkInService ??
      CheckInService(
        sosService: widget.useDemo
            ? DemoSosService()
            : AndroidSosService(allowNativeSms: widget.allowNativeSms),
      );
  late final bool _ownsCheckIn = widget.checkInService == null;
  final _moderation = SafetyModerationService();

  bool _holdingSos = false;
  double _holdProgress = 0;

  @override
  void dispose() {
    if (_ownsCheckIn) {
      _checkIn.dispose();
    }
    _moderation.dispose();
    super.dispose();
  }

  Future<void> _call112() async {
    final uri = Uri.parse('tel:112');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _startHoldSos() async {
    setState(() {
      _holdingSos = true;
      _holdProgress = 0;
    });
    for (var i = 1; i <= 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!mounted || !_holdingSos) return;
      setState(() => _holdProgress = i / 10);
    }
    if (!mounted || !_holdingSos) return;
    setState(() => _holdingSos = false);
    Navigator.pop(context);
    widget.onTriggerSos();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.shield_rounded, color: AlongsideTheme.emergencyRed),
                SizedBox(width: 8),
                Text(
                  'Safety Centre',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Hold SOS for 2 seconds to alert your pack and contacts. No accidental taps.',
              style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
            ),
            const SizedBox(height: 16),

            // Hold-to-SOS + 112 Call
            GestureDetector(
              onLongPressStart: (_) => _startHoldSos(),
              onLongPressEnd: (_) => setState(() {
                _holdingSos = false;
                _holdProgress = 0;
              }),
              child: Container(
                width: double.infinity,
                height: 64,
                decoration: BoxDecoration(
                  color: AlongsideTheme.emergencyRed,
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_holdingSos)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: _holdProgress,
                          heightFactor: 1,
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.25),
                          ),
                        ),
                      ),
                    Text(
                      _holdingSos
                          ? 'Keep holding...'
                          : 'HOLD 2s FOR SOS ALERT',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _call112,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AlongsideTheme.emergencyRed,
                  side: const BorderSide(color: AlongsideTheme.emergencyRed),
                ),
                icon: const Icon(Icons.call_rounded),
                label: const Text('Call 112 Emergency'),
              ),
            ),
            const SizedBox(height: 14),

            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.medical_services_rounded,
                      color: AlongsideTheme.emergencyRed,
                    ),
                    title: const Text(
                      'Emergency & Medical Card',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Blood group, allergies, SOS contacts'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => EmergencyCardSheet(
                          repository: widget.emergencyCardRepository,
                          enableSilentSosAudio: widget.enableSilentSosAudio,
                          silentSosAudioService: widget.silentSosAudioService,
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.share_location_rounded,
                      color: AlongsideTheme.successGreen,
                    ),
                    title: const Text(
                      'Live Trip-Share, Check-in & Privacy',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      _tripShare is UnavailableTripShareService
                          ? 'Check-in timer & privacy active · Trip-Share requires backend URL'
                          : 'Share live link, set destination timer, block/report',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => SafetyPrivacySheet(
                          tripShareService: _tripShare,
                          checkInService: _checkIn,
                          moderationService: _moderation,
                          emergencyCardRepository: widget.emergencyCardRepository,
                          members: widget.members,
                          currentLat: widget.currentLat,
                          currentLng: widget.currentLng,
                          onSilentLeave: widget.onSilentLeave,
                          onDeleteAllData: widget.onDeleteAllData,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
