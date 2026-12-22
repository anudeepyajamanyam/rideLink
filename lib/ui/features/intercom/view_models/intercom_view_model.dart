import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../data/repositories/ride_repository.dart';
import '../../../../data/services/audio_sharing_service.dart';
import '../../../../data/services/bluetooth_audio_service.dart';
import '../../../../data/services/deep_link_service.dart';
import '../../../../data/services/network_resilience_service.dart';
import '../../../../data/services/webrtc_intercom_service.dart';
import '../../../../domain/models/headset_device.dart';
import '../../../../domain/models/ride_group.dart';
import '../../../../domain/models/rider.dart';

class IntercomViewModel extends ChangeNotifier {
  IntercomViewModel({
    required RideRepository rideRepository,
    required BluetoothAudioService bluetoothService,
    required WebRtcIntercomService webrtcService,
    required NetworkResilienceService networkService,
    DeepLinkService? deepLinkService,
    AudioSharingService? audioSharingService,
  })  : _rideRepository = rideRepository,
        _bluetoothService = bluetoothService,
        _webrtcService = webrtcService,
        _networkService = networkService,
        _deepLinkService = deepLinkService ?? AppLinksDeepLinkService(),
        _audioSharingService =
            audioSharingService ?? AndroidAudioSharingService() {
    _init();
  }

  final RideRepository _rideRepository;
  final BluetoothAudioService _bluetoothService;
  final WebRtcIntercomService _webrtcService;
  final NetworkResilienceService _networkService;
  final DeepLinkService _deepLinkService;
  final AudioSharingService _audioSharingService;

  StreamSubscription<RideGroup?>? _groupSub;
  StreamSubscription<List<Rider>>? _membersSub;
  StreamSubscription<QuickPingMessage>? _pingSub;

  RideGroup? _group;
  RideGroup? get group => _group;

  List<Rider> _members = const [];
  List<Rider> get members => _members;

  List<HeadsetDevice> _headsets = const [];
  List<HeadsetDevice> get headsets => _headsets;

  HeadsetDevice? _selectedHeadset;
  HeadsetDevice? get selectedHeadset => _selectedHeadset;

  final List<QuickPingMessage> _recentPings = [];
  List<QuickPingMessage> get recentPings => List.unmodifiable(_recentPings);

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  bool _isVoiceRoomActive = false;
  bool get isVoiceRoomActive => _isVoiceRoomActive;

  bool _isOpenMic = false;
  bool get isOpenMic => _isOpenMic;

  bool _isPttPressed = false;
  bool get isPttPressed => _isPttPressed;

  bool _isBluetoothRouted = false;
  bool get isBluetoothRouted => _isBluetoothRouted;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  bool get isFirebaseBacked => _rideRepository.isFirebaseBacked;
  AudioSharingState get audioSharingState => _audioSharingService.state;
  NetworkMode get networkMode => _networkService.selectedMode;
  SignalQuality get signalQuality => _networkService.signalQuality;
  int get bitrateKbps => _networkService.estimatedBitrateKbps;
  int get pendingQueueCount => _networkService.pendingQueueCount;

  void _init() {
    _networkService.addListener(notifyListeners);
    _audioSharingService.addListener(notifyListeners);
    _networkService.startMonitoring();
    _audioSharingService.refreshMediaState();

    _pingSub = _networkService.incomingPings.listen((ping) {
      _recentPings.insert(0, ping);
      if (_recentPings.length > 5) _recentPings.removeLast();
      notifyListeners();
    });

    _groupSub = _rideRepository.watchCurrentGroup().listen((group) {
      _group = group;
      if (group != null) {
        _membersSub?.cancel();
        _membersSub = _rideRepository.watchMembers(group.id).listen((list) {
          _members = list;
          _syncVoiceDucking();
          notifyListeners();
        });
      }
      notifyListeners();
    });
    refreshConnectedHeadsets();
  }

  void setNetworkMode(NetworkMode mode) {
    _networkService.setMode(mode);
    final bitrateBps = _networkService.estimatedBitrateKbps * 1000;
    _webrtcService.setMaxBitrateBps(bitrateBps);
    _statusMessage = switch (mode) {
      NetworkMode.auto => 'Adaptive bitrate enabled',
      NetworkMode.cellular => 'Standard cellular voice (32 kbps)',
      NetworkMode.lowBandwidth => 'Low-BW Opus mode (10 kbps) for patchy signal',
      NetworkMode.localMesh => 'Offline Local Mesh active (Wi-Fi Direct / Hotspot)',
    };
    notifyListeners();
  }

  Future<void> sendQuickPing(String text) async {
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    final sender = self?.displayName ?? 'You';
    final useMesh = _networkService.signalQuality == SignalQuality.offline ||
        _networkService.selectedMode == NetworkMode.localMesh;

    final sent = await _networkService.broadcastLocalPing(
      senderName: sender,
      text: text,
    );

    _recentPings.insert(
      0,
      QuickPingMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: 'You',
        text: text,
        timestamp: DateTime.now(),
        viaMesh: useMesh,
        isQueued: !sent && useMesh,
      ),
    );
    if (_recentPings.length > 5) _recentPings.removeLast();
    _statusMessage = useMesh
        ? 'Broadcast "$text" via Local Mesh'
        : 'Ping sent: "$text"';
    notifyListeners();
  }

  Future<void> refreshConnectedHeadsets({bool requestPermissions = false}) async {
    if (requestPermissions) {
      await _bluetoothService.requestBluetoothAndMicPermissions();
    }
    final connected = await _bluetoothService.getConnectedHeadsets();
    _headsets = connected;
    if (_selectedHeadset == null && _headsets.isNotEmpty) {
      _selectedHeadset = _headsets.firstWhere(
        (d) => d.isConnected,
        orElse: () => _headsets.first,
      );
    }
    notifyListeners();
  }

  Future<void> openSystemBluetoothSettings() async {
    await _bluetoothService.openBluetoothSettings();
  }

  Future<void> scanForIntercoms() async {
    _isScanning = true;
    _statusMessage = 'Scanning paired & nearby Bluetooth intercoms...';
    notifyListeners();

    await _bluetoothService.requestBluetoothAndMicPermissions();
    final connected = await _bluetoothService.getConnectedHeadsets();
    final nearby = await _bluetoothService.scanNearbyIntercoms();

    final merged = <String, HeadsetDevice>{
      for (final d in connected) d.name: d,
      for (final d in nearby) d.name: d,
    };

    _headsets = merged.values.toList();
    _isScanning = false;
    _statusMessage = _headsets.isEmpty
        ? 'No Bluetooth headset found. Pair your intercom in Android Bluetooth settings first, then tap Scan.'
        : 'Found ${_headsets.length} Bluetooth device(s)';
    notifyListeners();
  }

  Future<void> selectHeadset(HeadsetDevice device) async {
    final updatedDevice = device.copyWith(isConnected: true, isPaired: true);
    _headsets = _headsets
        .map(
          (d) => d.id == device.id
              ? updatedDevice
              : d.copyWith(isConnected: false),
        )
        .toList();
    _selectedHeadset = updatedDevice;

    final routed = await _bluetoothService.routeVoiceToBluetooth(true);
    _isBluetoothRouted = routed;

    final currentGroup = _group;
    if (currentGroup != null) {
      await _rideRepository.updateSelfState(
        rideId: currentGroup.id,
        intercomBrand: device.name,
      );
    }
    _statusMessage = 'Connected to ${device.name}';
    notifyListeners();
  }

  Future<void> toggleVoiceRoom() async {
    final currentGroup = _group;
    if (currentGroup == null) return;

    if (_isVoiceRoomActive) {
      await _webrtcService.leaveVoiceRoom();
      await _bluetoothService.routeVoiceToBluetooth(false);
      _isVoiceRoomActive = false;
      _isOpenMic = false;
      _isPttPressed = false;
      _isBluetoothRouted = false;
      await _rideRepository.updateSelfState(
        rideId: currentGroup.id,
        isSpeaking: false,
        isMuted: true,
      );
      _statusMessage = 'Disconnected from voice channel';
    } else {
      await _bluetoothService.requestBluetoothAndMicPermissions();
      final routed = await _bluetoothService.routeVoiceToBluetooth(true);
      _isBluetoothRouted = routed;

      await _webrtcService.joinVoiceRoom(
        rideId: currentGroup.id,
        selfUid: _rideRepository.currentUserId,
        peerUids: currentGroup.memberIds,
      );
      if (_audioSharingService.state.multitaskingEnabled) {
        await _audioSharingService.setMultitasking(true);
      }
      _isVoiceRoomActive = true;
      _webrtcService.setMicMuted(!_isOpenMic);
      _syncVoiceDucking();
      _statusMessage = _networkService.signalQuality == SignalQuality.offline
          ? 'Local Mesh voice ready'
          : 'Live on ${currentGroup.name}';
    }
    notifyListeners();
  }

  Future<void> toggleOpenMic() async {
    _isOpenMic = !_isOpenMic;
    final speaking = _isOpenMic || _isPttPressed;
    _webrtcService.setMicMuted(!speaking);
    _syncVoiceDucking();
    final currentGroup = _group;
    if (currentGroup != null) {
      await _rideRepository.updateSelfState(
        rideId: currentGroup.id,
        isSpeaking: speaking,
        isMuted: !speaking,
      );
    }
    notifyListeners();
  }

  Future<void> setPttPressed(bool pressed) async {
    if (!_isVoiceRoomActive) return;
    _isPttPressed = pressed;
    final speaking = _isOpenMic || _isPttPressed;
    _webrtcService.setMicMuted(!speaking);
    _syncVoiceDucking();
    final currentGroup = _group;
    if (currentGroup != null) {
      await _rideRepository.updateSelfState(
        rideId: currentGroup.id,
        isSpeaking: speaking,
        isMuted: !speaking,
      );
    }
    notifyListeners();
  }

  Future<void> createRideGroup({
    required String groupName,
    required String riderName,
    required String bikeName,
  }) async {
    await _rideRepository.createRideGroup(
      groupName: groupName,
      riderName: riderName,
      bikeName: bikeName,
      intercomBrand: _selectedHeadset?.name ?? 'Bluetooth Intercom',
    );
    _statusMessage = 'Created "$groupName"';
    notifyListeners();
  }

  Future<bool> joinRideByCode({
    required String code,
    required String riderName,
    required String bikeName,
  }) async {
    final joined = await _rideRepository.joinRideByCode(
      code: code,
      riderName: riderName,
      bikeName: bikeName,
      intercomBrand: _selectedHeadset?.name ?? 'Bluetooth Intercom',
    );
    if (joined == null) {
      _statusMessage = 'No active ride found for "$code"';
      notifyListeners();
      return false;
    }
    _statusMessage = 'Joined ${joined.name}';
    notifyListeners();
    return true;
  }

  Future<void> addMemberManually({
    required String name,
    required String bikeName,
    required String intercomBrand,
    RiderRole role = RiderRole.member,
  }) async {
    final g = _group;
    if (g == null) return;
    await _rideRepository.addMemberManually(
      rideId: g.id,
      name: name,
      bikeName: bikeName,
      intercomBrand: intercomBrand,
      role: role,
    );
    _statusMessage = 'Added $name to ${g.name}';
    notifyListeners();
  }

  Future<void> usePhoneAudio() async {
    _selectedHeadset = null;
    await _bluetoothService.routeVoiceToBluetooth(false);
    _isBluetoothRouted = false;
    final g = _group;
    if (g != null) {
      await _rideRepository.updateSelfState(
        rideId: g.id,
        intercomBrand: 'Phone / Earbuds',
      );
    }
    _statusMessage = 'Switched to Phone / Earbuds audio';
    notifyListeners();
  }

  Future<void> shareCurrentAlongside() async {
    final g = _group;
    if (g == null) return;
    await _deepLinkService.shareRideInvite(rideName: g.name, roomCode: g.code);
  }

  Future<void> cycleSelfRole() async {
    final g = _group;
    if (g == null) return;
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    final current = self?.role ?? RiderRole.member;
    final next = switch (current) {
      RiderRole.lead => RiderRole.sweep,
      RiderRole.sweep => RiderRole.member,
      RiderRole.member => RiderRole.lead,
    };
    await _rideRepository.updateSelfState(rideId: g.id, role: next);
    _statusMessage = 'Role set to ${next.label}';
    notifyListeners();
  }

  void _syncVoiceDucking() {
    final someoneSpeaking = _isVoiceRoomActive &&
        (_isPttPressed ||
            _isOpenMic ||
            _members.any((m) => m.isSpeaking && !m.isMuted));
    _audioSharingService.onVoiceActivityChanged(someoneSpeaking);
  }

  Future<void> setAudioMultitasking(bool enabled) async {
    await _audioSharingService.setMultitasking(enabled);
    _statusMessage = enabled
        ? 'Talk + Music Multitasking ON'
        : 'Talk + Music Multitasking OFF';
    notifyListeners();
  }

  Future<void> setAutoDuckMusic(bool enabled, {int? duckPercent}) async {
    await _audioSharingService.setAutoDuck(enabled, duckPercent: duckPercent);
  }

  Future<void> togglePackAudioSharing(
    bool enabled, {
    String? vibeLabel,
  }) async {
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    final dj = self?.displayName ?? 'You';
    await _audioSharingService.setShareWithPack(
      enabled,
      djName: dj,
      vibeLabel: vibeLabel,
    );
    if (enabled && _group != null) {
      final label = vibeLabel ?? _audioSharingService.state.sharedVibeLabel;
      await sendQuickPing('🎵 Audio Share: $label');
    } else {
      _statusMessage = 'Pack Audio Sharing stopped';
      notifyListeners();
    }
  }

  Future<void> sendMusicMediaAction(String action) async {
    await _audioSharingService.sendMediaAction(action);
  }

  Future<void> refreshMediaPlaybackState() async {
    await _audioSharingService.refreshMediaState();
  }

  @override
  void dispose() {
    _networkService.removeListener(notifyListeners);
    _audioSharingService.removeListener(notifyListeners);
    _pingSub?.cancel();
    _groupSub?.cancel();
    _membersSub?.cancel();
    super.dispose();
  }
}
