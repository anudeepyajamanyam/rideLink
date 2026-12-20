import 'package:flutter/foundation.dart';
import '../../domain/models/rider.dart';
import 'webrtc_intercom_service.dart';

enum RoomAlertKind { sos, crash, quickStatus }

class RoomAlertEvent {
  const RoomAlertEvent({
    required this.roomId,
    required this.senderName,
    required this.kind,
    required this.message,
    required this.timestamp,
  });

  final String roomId;
  final String senderName;
  final RoomAlertKind kind;
  final String message;
  final DateTime timestamp;
}

class JoinedRoomSlot {
  const JoinedRoomSlot({
    required this.roomId,
    required this.name,
    this.parentRoomId,
    this.isPrivateChannel = false,
    this.isLiveAudio = false,
    this.unreadAlerts = 0,
  });

  final String roomId;
  final String name;
  final String? parentRoomId;
  final bool isPrivateChannel;
  final bool isLiveAudio;
  final int unreadAlerts;

  bool get isSubChannel => parentRoomId != null;

  JoinedRoomSlot copyWith({
    bool? isLiveAudio,
    int? unreadAlerts,
  }) {
    return JoinedRoomSlot(
      roomId: roomId,
      name: name,
      parentRoomId: parentRoomId,
      isPrivateChannel: isPrivateChannel,
      isLiveAudio: isLiveAudio ?? this.isLiveAudio,
      unreadAlerts: unreadAlerts ?? this.unreadAlerts,
    );
  }
}

/// Real multi-room coordinator:
/// - Hard limit of 3 joined rooms (including sub-channels & private channels).
/// - Only ONE room holds the live audio subscription; standby rooms receive
///   data alerts only (SOS, crash, quick status) with unread badges.
/// - Mute-on-switch is enforced automatically whenever changing the live room.
/// - Priority talk is strictly gated to [RiderRole.lead].
/// - Tracks real byte counters reported by WebRTC `getStats`.
class MultiRoomCoordinator extends ChangeNotifier {
  static const int maxRooms = 3;

  final List<JoinedRoomSlot> _rooms = [];
  List<JoinedRoomSlot> get rooms => List.unmodifiable(_rooms);

  String? _liveRoomId;
  String? get liveRoomId => _liveRoomId;

  bool _micMuted = true;
  bool get micMuted => _micMuted;

  bool _priorityTalkActive = false;
  bool get priorityTalkActive => _priorityTalkActive;

  int _totalBytesSent = 0;
  int _totalBytesReceived = 0;
  int get totalBytesSent => _totalBytesSent;
  int get totalBytesReceived => _totalBytesReceived;
  double get totalDataMb =>
      (_totalBytesSent + _totalBytesReceived) / (1024 * 1024);

  final List<RoomAlertEvent> _recentAlerts = [];
  List<RoomAlertEvent> get recentAlerts => List.unmodifiable(_recentAlerts);

  /// Joins a room (or sub-channel / private channel). Returns `false` if the
  /// 3-room limit has already been reached.
  bool joinRoom({
    required String roomId,
    required String name,
    String? parentRoomId,
    bool isPrivateChannel = false,
  }) {
    if (_rooms.any((r) => r.roomId == roomId)) return true;
    if (_rooms.length >= maxRooms) return false;

    final makeLive = _liveRoomId == null;
    _rooms.add(
      JoinedRoomSlot(
        roomId: roomId,
        name: name,
        parentRoomId: parentRoomId,
        isPrivateChannel: isPrivateChannel,
        isLiveAudio: makeLive,
      ),
    );
    if (makeLive) {
      _liveRoomId = roomId;
    }
    notifyListeners();
    return true;
  }

  /// Switches the live audio room, automatically muting the mic (mute-on-switch)
  /// and clearing unread alert badges on the newly live room.
  bool switchLiveRoom(String roomId) {
    if (!_rooms.any((r) => r.roomId == roomId)) return false;
    _liveRoomId = roomId;
    _micMuted = true;
    _priorityTalkActive = false;
    for (var i = 0; i < _rooms.length; i++) {
      final r = _rooms[i];
      _rooms[i] = r.copyWith(
        isLiveAudio: r.roomId == roomId,
        unreadAlerts: r.roomId == roomId ? 0 : r.unreadAlerts,
      );
    }
    notifyListeners();
    return true;
  }

  void leaveRoom(String roomId) {
    _rooms.removeWhere((r) => r.roomId == roomId);
    if (_liveRoomId == roomId) {
      _liveRoomId = _rooms.isNotEmpty ? _rooms.first.roomId : null;
      _micMuted = true;
      _priorityTalkActive = false;
      for (var i = 0; i < _rooms.length; i++) {
        _rooms[i] = _rooms[i].copyWith(isLiveAudio: _rooms[i].roomId == _liveRoomId);
      }
    }
    notifyListeners();
  }

  /// Delivers a data alert (SOS, crash, quick status) to any joined room.
  /// If the room is on standby, increments its unread badge.
  void receiveRoomAlert(RoomAlertEvent event) {
    _recentAlerts.insert(0, event);
    if (_recentAlerts.length > 30) _recentAlerts.removeLast();

    final idx = _rooms.indexWhere((r) => r.roomId == event.roomId);
    if (idx != -1 && event.roomId != _liveRoomId) {
      _rooms[idx] = _rooms[idx].copyWith(unreadAlerts: _rooms[idx].unreadAlerts + 1);
    }
    notifyListeners();
  }

  /// Enables or disables priority talk. Strictly allowed for [RiderRole.lead].
  bool setPriorityTalk({
    required bool enabled,
    required RiderRole selfRole,
  }) {
    if (enabled && selfRole != RiderRole.lead) {
      return false;
    }
    _priorityTalkActive = enabled;
    if (enabled) _micMuted = false;
    notifyListeners();
    return true;
  }

  void setMicMuted(bool muted) {
    _micMuted = muted;
    notifyListeners();
  }

  /// Updates real byte counters from WebRTC `getStats()`.
  void recordVoiceStats(VoiceStatsSnapshot snapshot) {
    _totalBytesSent = snapshot.bytesSent;
    _totalBytesReceived = snapshot.bytesReceived;
    notifyListeners();
  }
}
