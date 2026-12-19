import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Manages WebRTC voice room audio & Firestore SDP/ICE signaling.
///
/// Each rider connects their own Bluetooth intercom to their phone; this service
/// bridges all riders in the same Ride Group into a single voice mesh so
/// Cardo, Sena, FreedConn, and generic headsets can talk together.
class WebRtcIntercomService {
  WebRtcIntercomService({FirebaseFirestore? firestore}) : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _peers = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _signalSub;

  bool _isInRoom = false;
  bool get isInRoom => _isInRoom;

  bool _isMicMuted = true;
  bool get isMicMuted => _isMicMuted;

  static const Map<String, dynamic> _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
  };

  Future<void> joinVoiceRoom({
    required String rideId,
    required String selfUid,
    required List<String> peerUids,
  }) async {
    if (_isInRoom) return;
    _isInRoom = true;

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
      // On emulators or devices without mic, keep room state active for UI/signaling.
    }

    final firestore = _firestore;
    if (firestore == null) return;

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

  void setMicMuted(bool muted) {
    _isMicMuted = muted;
    final audioTracks = _localStream?.getAudioTracks() ?? const [];
    for (final track in audioTracks) {
      track.enabled = !muted;
    }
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
    await _signalSub?.cancel();
    _signalSub = null;

    for (final pc in _peers.values) {
      await pc.close();
    }
    _peers.clear();

    await _localStream?.dispose();
    _localStream = null;
  }
}
