import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'turn_credential_client.dart';

/// Real Voice Activity Detector (energy threshold + hangover timer) driven by
/// WebRTC `getStats` `audioLevel` samples (range `0.0` .. `1.0`).
class VadDetector {
  VadDetector({
    this.threshold = 0.04,
    this.hangover = const Duration(milliseconds: 650),
  });

  final double threshold;
  final Duration hangover;

  bool _speaking = false;
  DateTime? _lastAboveAt;

  bool get isSpeaking => _speaking;

  /// Returns `true` when the speaking state changed.
  bool processLevel(double level, DateTime now) {
    final prev = _speaking;
    if (level >= threshold) {
      _lastAboveAt = now;
      _speaking = true;
    } else if (_speaking && _lastAboveAt != null) {
      if (now.difference(_lastAboveAt!) >= hangover) {
        _speaking = false;
      }
    }
    return prev != _speaking;
  }

  void reset() {
    _speaking = false;
    _lastAboveAt = null;
  }
}

/// Computes exponential backoff delays for auto-rejoin after network loss.
class ReconnectBackoff {
  const ReconnectBackoff({
    this.initialSeconds = 1,
    this.maxSeconds = 30,
  });

  final int initialSeconds;
  final int maxSeconds;

  Duration delayForAttempt(int attempt) {
    final shift = attempt.clamp(0, 6);
    final secs = (initialSeconds * (1 << shift)).clamp(initialSeconds, maxSeconds);
    return Duration(seconds: secs);
  }
}

class VoiceStatsSnapshot {
  const VoiceStatsSnapshot({
    required this.bytesSent,
    required this.bytesReceived,
    required this.audioLevel,
    required this.isSpeaking,
  });

  final int bytesSent;
  final int bytesReceived;
  final double audioLevel;
  final bool isSpeaking;

  double get totalMb => (bytesSent + bytesReceived) / (1024 * 1024);
}

/// Manages WebRTC voice room audio, TURN relay support, bitrate caps,
/// real VAD from `getStats`, byte counters, and Firestore SDP/ICE signaling.
class WebRtcIntercomService {
  WebRtcIntercomService({
    FirebaseFirestore? firestore,
    this.turnServerUrl = '',
    this.turnCredentialClient,
    VadDetector? vadDetector,
    ReconnectBackoff? backoff,
  })  : _firestore = firestore,
        _vad = vadDetector ?? VadDetector(),
        _backoff = backoff ?? const ReconnectBackoff();

  final FirebaseFirestore? _firestore;
  final String turnServerUrl;
  final TurnCredentialClient? turnCredentialClient;
  final VadDetector _vad;
  final ReconnectBackoff _backoff;
  EphemeralTurnCredentials? _ephemeralTurn;

  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _peers = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _signalSub;
  Timer? _statsTimer;
  Timer? _rejoinTimer;

  String? _activeRideId;
  String? _activeSelfUid;
  List<String> _activePeerUids = const [];
  int _rejoinAttempt = 0;
  int _maxAudioBitrateBps = 32000;

  bool _isInRoom = false;
  bool get isInRoom => _isInRoom;

  bool _isMicMuted = true;
  bool get isMicMuted => _isMicMuted;

  int get maxAudioBitrateBps => _maxAudioBitrateBps;

  final _statsController = StreamController<VoiceStatsSnapshot>.broadcast();
  Stream<VoiceStatsSnapshot> get statsStream => _statsController.stream;

  final _speakingController = StreamController<bool>.broadcast();
  Stream<bool> get speakingStream => _speakingController.stream;

  VoiceStatsSnapshot _lastStats = const VoiceStatsSnapshot(
    bytesSent: 0,
    bytesReceived: 0,
    audioLevel: 0,
    isSpeaking: false,
  );
  VoiceStatsSnapshot get lastStats => _lastStats;

  void Function()? onReconnected;

  /// Builds WebRTC ICE configuration using time-limited TURN credentials fetched
  /// from the Cloudflare Token Worker (never static credentials in the APK).
  static Map<String, dynamic> buildIceConfig({
    String turnServerUrl = '',
    EphemeralTurnCredentials? ephemeralTurn,
  }) {
    final servers = <Map<String, dynamic>>[
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ];
    if (ephemeralTurn != null && !ephemeralTurn.isExpired && ephemeralTurn.urls.isNotEmpty) {
      servers.add(ephemeralTurn.toIceServerMap());
    } else if (turnServerUrl.trim().isNotEmpty) {
      servers.add({'urls': turnServerUrl.trim()});
    }
    return {'iceServers': servers};
  }

  Map<String, dynamic> get _iceConfig => buildIceConfig(
        turnServerUrl: turnServerUrl,
        ephemeralTurn: _ephemeralTurn,
      );

  Future<void> _refreshTurnCredentialsIfNeeded(String selfUid) async {
    final client = turnCredentialClient;
    if (client == null) return;
    if (_ephemeralTurn != null && !_ephemeralTurn!.isExpired) return;
    _ephemeralTurn = await client.fetchCredentials(identity: selfUid);
  }

  Future<void> joinVoiceRoom({
    required String rideId,
    required String selfUid,
    required List<String> peerUids,
  }) async {
    if (_isInRoom) return;
    _isInRoom = true;
    _activeRideId = rideId;
    _activeSelfUid = selfUid;
    _activePeerUids = List<String>.from(peerUids);
    _rejoinAttempt = 0;

    await _refreshTurnCredentialsIfNeeded(selfUid);

    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      setMicMuted(_isMicMuted);
    } catch (_) {
      // On emulators or devices without mic, keep room state active for signaling.
    }

    final firestore = _firestore;
    if (firestore != null) {
      _signalSub = firestore
          .collection('rides')
          .doc(rideId)
          .collection('signals')
          .where('toUid', isEqualTo: selfUid)
          .snapshots()
          .listen((snapshot) async {
        for (final change in snapshot.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final data = change.doc.data();
          if (data == null) continue;
          await _handleSignal(rideId, selfUid, data);
        }
      });

      for (final peerUid in peerUids) {
        if (peerUid == selfUid) continue;
        if (selfUid.compareTo(peerUid) < 0) {
          await _createOfferForPeer(rideId, selfUid, peerUid);
        }
      }
    }

    _startStatsPolling();
  }

  void setMicMuted(bool muted) {
    _isMicMuted = muted;
    final audioTracks = _localStream?.getAudioTracks() ?? const [];
    for (final track in audioTracks) {
      track.enabled = !muted;
    }
    if (muted) {
      _vad.reset();
      _speakingController.add(false);
    }
  }

  /// Applies real bitrate cap to all active audio `RTCRtpSender` instances
  /// (e.g. `10000` bps for Low-BW 2G, `20000` fair, `32000` cellular).
  Future<void> setMaxBitrateBps(int bitrateBps) async {
    _maxAudioBitrateBps = bitrateBps.clamp(6000, 64000);
    for (final pc in _peers.values) {
      try {
        final senders = await pc.getSenders();
        for (final sender in senders) {
          if (sender.track?.kind != 'audio') continue;
          final params = sender.parameters;
          final encodings = params.encodings;
          if (encodings != null && encodings.isNotEmpty) {
            for (final enc in encodings) {
              enc.maxBitrate = _maxAudioBitrateBps;
            }
            await sender.setParameters(params);
          }
        }
      } catch (_) {}
    }
  }

  void _startStatsPolling() {
    _statsTimer?.cancel();
    _statsTimer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      await _pollStats();
    });
  }

  Future<void> _pollStats() async {
    if (_peers.isEmpty) return;
    var sent = 0;
    var received = 0;
    var level = 0.0;

    for (final pc in _peers.values) {
      try {
        final reports = await pc.getStats();
        for (final r in reports) {
          final v = r.values;
          if (r.type == 'outbound-rtp' && v['kind'] == 'audio') {
            sent += (v['bytesSent'] as num?)?.toInt() ?? 0;
          } else if (r.type == 'inbound-rtp' && v['kind'] == 'audio') {
            received += (v['bytesReceived'] as num?)?.toInt() ?? 0;
          } else if (r.type == 'media-source' && v['kind'] == 'audio') {
            final lvl = (v['audioLevel'] as num?)?.toDouble() ?? 0.0;
            if (lvl > level) level = lvl;
          }
        }
      } catch (_) {}
    }

    if (!_isMicMuted && _vad.processLevel(level, DateTime.now())) {
      _speakingController.add(_vad.isSpeaking);
    }

    _lastStats = VoiceStatsSnapshot(
      bytesSent: sent,
      bytesReceived: received,
      audioLevel: level,
      isSpeaking: !_isMicMuted && _vad.isSpeaking,
    );
    _statsController.add(_lastStats);
  }

  void _scheduleRejoin() {
    if (!_isInRoom || _activeRideId == null || _activeSelfUid == null) return;
    if (_rejoinTimer?.isActive ?? false) return;
    final delay = _backoff.delayForAttempt(_rejoinAttempt++);
    _rejoinTimer = Timer(delay, () async {
      final rideId = _activeRideId;
      final selfUid = _activeSelfUid;
      if (!_isInRoom || rideId == null || selfUid == null) return;
      _ephemeralTurn = null;
      await _refreshTurnCredentialsIfNeeded(selfUid);
      for (final pc in _peers.values) {
        await pc.close();
      }
      _peers.clear();
      for (final peerUid in _activePeerUids) {
        if (peerUid == selfUid) continue;
        if (selfUid.compareTo(peerUid) < 0) {
          await _createOfferForPeer(rideId, selfUid, peerUid);
        }
      }
    });
  }

  Future<RTCPeerConnection> _getOrCreatePeer(
    String rideId,
    String selfUid,
    String peerUid,
  ) async {
    final existing = _peers[peerUid];
    if (existing != null) return existing;

    final pc = await createPeerConnection(_iceConfig);
    final local = _localStream;
    if (local != null) {
      for (final track in local.getAudioTracks()) {
        await pc.addTrack(track, local);
      }
    }

    pc.onIceConnectionState = (state) {
      if (state == RTCIceConnectionState.RTCIceConnectionStateDisconnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _scheduleRejoin();
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateConnected &&
          _rejoinAttempt > 0) {
        _rejoinAttempt = 0;
        onReconnected?.call();
      }
    };

    pc.onIceCandidate = (candidate) {
      final firestore = _firestore;
      if (firestore == null || candidate.candidate == null) return;
      firestore.collection('rides').doc(rideId).collection('signals').add({
        'fromUid': selfUid,
        'toUid': peerUid,
        'type': 'candidate',
        'candidate': candidate.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    };

    _peers[peerUid] = pc;
    await setMaxBitrateBps(_maxAudioBitrateBps);
    return pc;
  }

  Future<void> _createOfferForPeer(
    String rideId,
    String selfUid,
    String peerUid,
  ) async {
    final firestore = _firestore;
    if (firestore == null) return;
    final pc = await _getOrCreatePeer(rideId, selfUid, peerUid);
    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);

    await firestore.collection('rides').doc(rideId).collection('signals').add({
      'fromUid': selfUid,
      'toUid': peerUid,
      'type': 'offer',
      'sdp': offer.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _handleSignal(
    String rideId,
    String selfUid,
    Map<String, dynamic> data,
  ) async {
    final fromUid = data['fromUid'] as String?;
    final type = data['type'] as String?;
    if (fromUid == null || type == null) return;

    final pc = await _getOrCreatePeer(rideId, selfUid, fromUid);
    if (type == 'offer') {
      final sdpMap = Map<String, dynamic>.from(data['sdp'] as Map);
      await pc.setRemoteDescription(
        RTCSessionDescription(sdpMap['sdp'] as String?, sdpMap['type'] as String?),
      );
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      await _firestore?.collection('rides').doc(rideId).collection('signals').add({
        'fromUid': selfUid,
        'toUid': fromUid,
        'type': 'answer',
        'sdp': answer.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else if (type == 'answer') {
      final sdpMap = Map<String, dynamic>.from(data['sdp'] as Map);
      await pc.setRemoteDescription(
        RTCSessionDescription(sdpMap['sdp'] as String?, sdpMap['type'] as String?),
      );
    } else if (type == 'candidate') {
      final cand = Map<String, dynamic>.from(data['candidate'] as Map);
      await pc.addCandidate(
        RTCIceCandidate(
          cand['candidate'] as String?,
          cand['sdpMid'] as String?,
          cand['sdpMLineIndex'] as int?,
        ),
      );
    }
  }

  Future<void> leaveVoiceRoom() async {
    _isInRoom = false;
    _activeRideId = null;
    _activeSelfUid = null;
    _activePeerUids = const [];
    _rejoinTimer?.cancel();
    _rejoinTimer = null;
    _statsTimer?.cancel();
    _statsTimer = null;
    _vad.reset();

    await _signalSub?.cancel();
    _signalSub = null;

    for (final pc in _peers.values) {
      await pc.close();
    }
    _peers.clear();

    await _localStream?.dispose();
    _localStream = null;
  }

  void dispose() {
    _rejoinTimer?.cancel();
    _statsTimer?.cancel();
    _statsController.close();
    _speakingController.close();
  }
}
