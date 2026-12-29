import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../data/repositories/ride_repository.dart';
import '../data/services/location_service.dart';
import '../data/services/network_resilience_service.dart';
import '../data/services/webrtc_intercom_service.dart';
import '../domain/models/ride_group.dart';
import '../domain/models/ride_pin.dart';
import '../domain/models/rider.dart';
import 'audio_router_service.dart';
import 'overpass_pitstop_service.dart';
import 'voice_announcer_service.dart';

enum CockpitAlertType {
  allGood('ALL_GOOD'),
  fuelStop('FUEL_STOP'),
  pitStop('PIT_STOP');

  const CockpitAlertType(this.wireType);
  final String wireType;
}

class CockpitRoomAlert {
  const CockpitRoomAlert({
    required this.type,
    required this.riderName,
    this.placeName,
    this.distanceLabel,
    this.lat,
    this.lon,
    required this.timestamp,
  });

  final CockpitAlertType type;
  final String riderName;
  final String? placeName;
  final String? distanceLabel;
  final double? lat;
  final double? lon;
  final DateTime timestamp;

  Map<String, dynamic> toPayload() {
    return {
      'type': type.wireType,
      'rider': riderName,
      if (placeName != null) 'place': placeName,
      if (distanceLabel != null) 'distance': distanceLabel,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
    };
  }
}

/// Syncs room members, 3-second GPS {lat, lon, heading, speed, status},
/// hands-free WebRTC open-mic voice, and TTS-announced group alerts.
class RoomSyncService extends ChangeNotifier {
  RoomSyncService({
    required RideRepository rideRepository,
    required WebRtcIntercomService webrtcService,
    required NetworkResilienceService networkService,
    required LocationService locationService,
    required AudioRouterService audioRouter,
    required VoiceAnnouncerService voiceAnnouncer,
    this.enableUdpMesh = true,
  })  : _rideRepository = rideRepository,
        _webrtcService = webrtcService,
        _networkService = networkService,
        _locationService = locationService,
        _audioRouter = audioRouter,
        _voiceAnnouncer = voiceAnnouncer {
    _init();
  }

  final RideRepository _rideRepository;
  final WebRtcIntercomService _webrtcService;
  final NetworkResilienceService _networkService;
  final LocationService _locationService;
  final AudioRouterService _audioRouter;
  final VoiceAnnouncerService _voiceAnnouncer;
  VoiceAnnouncerService get voiceAnnouncer => _voiceAnnouncer;
  final bool enableUdpMesh;

  StreamSubscription<RideGroup?>? _groupSub;
  StreamSubscription<List<Rider>>? _membersSub;
  StreamSubscription<List<RidePin>>? _pinsSub;
  Timer? _gpsSyncTimer;

  RideGroup? _group;
  RideGroup? get group => _group;

  List<Rider> _members = const [];
  List<Rider> get members => _members;

  List<RidePin> _pins = const [];
  List<RidePin> get pins => _pins;

  CockpitRoomAlert? _activeStopBanner;
  CockpitRoomAlert? get activeStopBanner => _activeStopBanner;

  Position? _selfPosition;
  Position? get selfPosition => _selfPosition;

  bool _isMicLive = false;
  bool get isMicLive => _isMicLive;

  bool _isVoiceConnected = false;
  bool get isVoiceConnected => _isVoiceConnected;

  String _selfStatus = 'Riding';
  String get selfStatus => _selfStatus;

  AudioRouterService get audioRouter => _audioRouter;

  void _init() {
    _audioRouter.addListener(notifyListeners);
    _groupSub = _rideRepository.watchCurrentGroup().listen((group) {
      _group = group;
      if (group != null) {
        _membersSub?.cancel();
        _membersSub = _rideRepository.watchMembers(group.id).listen((list) {
          _members = list;
          notifyListeners();
        });
        _pinsSub?.cancel();
        _pinsSub = _rideRepository.watchPins(group.id).listen((pinList) {
          _pins = pinList;
          notifyListeners();
        });
        _start3sGpsStream();
      } else {
        _gpsSyncTimer?.cancel();
        _membersSub?.cancel();
        _pinsSub?.cancel();
        _members = const [];
        _pins = const [];
        if (_isVoiceConnected) {
          _isVoiceConnected = false;
          _isMicLive = false;
          _webrtcService.leaveVoiceRoom();
        }
      }
      notifyListeners();
    });
  }

  Future<void> initializePreferences({bool fetchLocation = true}) async {
    await _audioRouter.loadPreferences();
    final savedMic = await _audioRouter.loadOpenMicPreference();
    _isMicLive = _isVoiceConnected && savedMic;
    if (fetchLocation) {
      await refreshSelfLocation();
    }
    notifyListeners();
  }

  Future<Position?> refreshSelfLocation() async {
    final pos = await _locationService.getCurrentPosition();
    if (pos != null) {
      _selfPosition = pos;
      notifyListeners();
    }
    return pos;
  }

  bool _gpsPollBusy = false;

  void _start3sGpsStream() {
    _gpsSyncTimer?.cancel();
    _gpsSyncTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final g = _group;
      if (g == null || _gpsPollBusy) return;
      _gpsPollBusy = true;
      try {
        final pos = await _locationService.getCurrentPosition();
        if (pos == null) return;
        _selfPosition = pos;
        await _rideRepository.updateSelfState(
          rideId: g.id,
          lat: pos.latitude,
          lng: pos.longitude,
          heading: pos.heading,
          speedKmh: pos.speed >= 0 ? pos.speed * 3.6 : 0,
        );
        notifyListeners();
      } finally {
        _gpsPollBusy = false;
      }
    });
  }

  Future<void> toggleOpenMic() async {
    final g = _group;
    _isMicLive = !_isMicLive;
    await _audioRouter.saveOpenMicPreference(_isMicLive);

    if (_isMicLive && !_isVoiceConnected && g != null) {
      if (_audioRouter.audioMode == CockpitAudioMode.bluetoothHeadset) {
        await _audioRouter.routeToBluetooth(true);
      } else {
        await _audioRouter.setSpeakerphoneOn(true);
      }
      await _webrtcService.joinVoiceRoom(
        rideId: g.id,
        selfUid: _rideRepository.currentUserId,
        peerUids: g.memberIds,
      );
      _isVoiceConnected = true;
    }

    _webrtcService.setMicMuted(!_isMicLive);
    if (g != null) {
      await _rideRepository.updateSelfState(
        rideId: g.id,
        isSpeaking: _isMicLive,
        isMuted: !_isMicLive,
      );
    }
    notifyListeners();
  }

  Future<void> toggleAudioRoute() async {
    await _audioRouter.toggleAudioMode();
    notifyListeners();
  }

  Future<void> sendAllGoodAlert() async {
    final riderName = _selfName;
    _selfStatus = 'All Good';
    final alert = CockpitRoomAlert(
      type: CockpitAlertType.allGood,
      riderName: riderName,
      timestamp: DateTime.now(),
    );
    if (enableUdpMesh) {
      unawaited(
        _networkService.broadcastLocalPing(
          senderName: riderName,
          text: 'All Good',
        ),
      );
    }
    await _voiceAnnouncer.announceAllGood(riderName);
    _activeStopBanner = alert;
    notifyListeners();
  }

  Future<void> sendFuelStopAlert(PitstopCandidate stop) async {
    final riderName = _selfName;
    _selfStatus = 'Needs Fuel';
    final g = _group;
    if (g != null) {
      await _rideRepository.addPin(
        g.id,
        RidePin(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          type: RidePinType.fuel,
          label: '${stop.name} (${stop.distanceLabel})',
          lat: stop.lat,
          lng: stop.lon,
          createdBy: _rideRepository.currentUserId,
          createdByName: riderName,
          createdAt: DateTime.now(),
        ),
      );
    }
    if (enableUdpMesh) {
      unawaited(
        _networkService.broadcastLocalPing(
          senderName: riderName,
          text: 'Fuel Stop: ${stop.name} (${stop.distanceLabel})',
        ),
      );
    }
    final alert = CockpitRoomAlert(
      type: CockpitAlertType.fuelStop,
      riderName: riderName,
      placeName: stop.name,
      distanceLabel: stop.distanceLabel,
      lat: stop.lat,
      lon: stop.lon,
      timestamp: DateTime.now(),
    );
    _activeStopBanner = alert;
    await _voiceAnnouncer.announceFuelStop(
      riderName: riderName,
      placeName: stop.name,
      distanceLabel: stop.distanceLabel,
    );
    notifyListeners();
  }

  Future<void> sendPitStopAlert(PitstopCandidate stop) async {
    final riderName = _selfName;
    _selfStatus = 'Pit Stop';
    final g = _group;
    if (g != null) {
      await _rideRepository.addPin(
        g.id,
        RidePin(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          type: RidePinType.rest,
          label: '${stop.name} (${stop.distanceLabel})',
          lat: stop.lat,
          lng: stop.lon,
          createdBy: _rideRepository.currentUserId,
          createdByName: riderName,
          createdAt: DateTime.now(),
        ),
      );
    }
    if (enableUdpMesh) {
      unawaited(
        _networkService.broadcastLocalPing(
          senderName: riderName,
          text: 'Pit Stop: ${stop.name} (${stop.distanceLabel})',
        ),
      );
    }
    final alert = CockpitRoomAlert(
      type: CockpitAlertType.pitStop,
      riderName: riderName,
      placeName: stop.name,
      distanceLabel: stop.distanceLabel,
      lat: stop.lat,
      lon: stop.lon,
      timestamp: DateTime.now(),
    );
    _activeStopBanner = alert;
    await _voiceAnnouncer.announcePitStop(
      riderName: riderName,
      placeName: stop.name,
      distanceLabel: stop.distanceLabel,
    );
    notifyListeners();
  }

  void clearStopBanner() {
    _activeStopBanner = null;
    notifyListeners();
  }

  String get _selfName {
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    return self?.displayName ?? 'You';
  }

  @override
  void dispose() {
    _gpsSyncTimer?.cancel();
    _groupSub?.cancel();
    _membersSub?.cancel();
    _pinsSub?.cancel();
    _audioRouter.removeListener(notifyListeners);
    super.dispose();
  }
}
