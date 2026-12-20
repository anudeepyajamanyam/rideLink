import 'dart:convert';
import 'package:http/http.dart' as http;
import 'webrtc_intercom_service.dart';

enum VoiceTransportKind {
  p2pMesh('P2P Mesh (≤4 riders)'),
  liveKitSfu('LiveKit SFU (5+ riders)');

  const VoiceTransportKind(this.label);
  final String label;
}

/// Unified voice transport abstraction allowing Alongside to run P2P WebRTC
/// for small packs (≤4 riders) and switch to a LiveKit SFU for larger packs.
abstract class VoiceTransport {
  VoiceTransportKind get kind;
  bool get isConnected;
  Future<void> connect({
    required String rideId,
    required String selfUid,
    List<String> peerUids = const [],
  });
  Future<void> disconnect();
  void setMuted(bool muted);
  Future<void> setMaxBitrateBps(int bitrateBps);
}

/// Real P2P WebRTC transport backed by [WebRtcIntercomService].
class WebRtcP2pVoiceTransport implements VoiceTransport {
  WebRtcP2pVoiceTransport(this._webrtc);

  final WebRtcIntercomService _webrtc;

  @override
  VoiceTransportKind get kind => VoiceTransportKind.p2pMesh;

  @override
  bool get isConnected => _webrtc.isInRoom;

  @override
  Future<void> connect({
    required String rideId,
    required String selfUid,
    List<String> peerUids = const [],
  }) =>
      _webrtc.joinVoiceRoom(
        rideId: rideId,
        selfUid: selfUid,
        peerUids: peerUids,
      );

  @override
  Future<void> disconnect() => _webrtc.leaveVoiceRoom();

  @override
  void setMuted(bool muted) => _webrtc.setMicMuted(muted);

  @override
  Future<void> setMaxBitrateBps(int bitrateBps) =>
      _webrtc.setMaxBitrateBps(bitrateBps);
}

/// Fetches short-lived LiveKit room tokens from `/backend/token-worker`.
class LiveKitTokenClient {
  LiveKitTokenClient({
    required this.tokenWorkerBaseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String tokenWorkerBaseUrl;
  final http.Client _client;

  Future<String?> fetchToken({
    required String roomName,
    required String identity,
  }) async {
    if (tokenWorkerBaseUrl.trim().isEmpty) return null;
    try {
      final resp = await _client.post(
        Uri.parse('$tokenWorkerBaseUrl/token'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'room': roomName,
          'identity': identity,
        }),
      );
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      return data['token'] as String?;
    } catch (_) {
      return null;
    }
  }
}

const String kLargeGroupLiveKitMessage =
    'Large groups need LiveKit, coming soon';

/// Selects the optimal voice transport for the current pack size.
/// Peer-to-peer WebRTC is the default for up to 4 riders. For groups > 4 when
/// LiveKit is disabled (feature flag off by default), callers should surface
/// [kLargeGroupLiveKitMessage] cleanly instead of failing.
VoiceTransportKind chooseVoiceTransportKind({
  required int riderCount,
  required bool liveKitConfigured,
}) {
  if (riderCount > 4 && liveKitConfigured) {
    return VoiceTransportKind.liveKitSfu;
  }
  return VoiceTransportKind.p2pMesh;
}

String? largeGroupWarning({
  required int riderCount,
  required bool enableLiveKit,
}) {
  if (riderCount > 4 && !enableLiveKit) {
    return kLargeGroupLiveKitMessage;
  }
  return null;
}

enum VoiceTransportMode { p2pWebRtc, liveKitSfu }

class VoiceRouteSelection {
  const VoiceRouteSelection(this.mode);
  final VoiceTransportMode mode;
}

class AdaptiveVoiceRouter {
  VoiceRouteSelection selectForGroupSize(int groupSize) {
    return VoiceRouteSelection(
      groupSize > 5 ? VoiceTransportMode.liveKitSfu : VoiceTransportMode.p2pWebRtc,
    );
  }
}
