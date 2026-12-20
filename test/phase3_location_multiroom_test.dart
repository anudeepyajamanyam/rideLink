import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/services/location_transport.dart';
import 'package:alongside/data/services/multi_room_coordinator.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/rider.dart';

void main() {
  group('Phase 3 location transport & multi-room coordinator', () {
    test('WebSocketLocationTransport surfaces missing URL error clearly',
        () async {
      final ws = WebSocketLocationTransport(wsBaseUrl: '');
      await ws.connect('ride_1');
      expect(ws.connectionState, LocationConnectionState.error);
      expect(ws.lastError, contains('not configured'));
    });

    test('MultiRoomCoordinator enforces 3-room cap, mute-on-switch, and standby badges',
        () {
      final coord = MultiRoomCoordinator();
      expect(coord.joinRoom(roomId: 'r1', name: 'Main Pack'), isTrue);
      expect(
        coord.joinRoom(
          roomId: 'r1_sweep',
          name: 'Sweep Sub',
          parentRoomId: 'r1',
        ),
        isTrue,
      );
      expect(
        coord.joinRoom(
          roomId: 'r_priv',
          name: 'Private',
          isPrivateChannel: true,
        ),
        isTrue,
      );
      // 4th room rejected
      expect(coord.joinRoom(roomId: 'r4', name: 'Overflow'), isFalse);
      expect(coord.rooms.length, 3);
      expect(coord.liveRoomId, 'r1');

      // Alert on standby room increments unread badge
      coord.receiveRoomAlert(
        RoomAlertEvent(
          roomId: 'r1_sweep',
          senderName: 'Karthik',
          kind: RoomAlertKind.sos,
          message: 'SOS triggered',
          timestamp: DateTime.now(),
        ),
      );
      expect(
        coord.rooms.firstWhere((r) => r.roomId == 'r1_sweep').unreadAlerts,
        1,
      );

      // Switching live room enforces mute-on-switch & clears unread badge
      coord.setMicMuted(false);
      expect(coord.switchLiveRoom('r1_sweep'), isTrue);
      expect(coord.liveRoomId, 'r1_sweep');
      expect(coord.micMuted, isTrue);
      expect(
        coord.rooms.firstWhere((r) => r.roomId == 'r1_sweep').unreadAlerts,
        0,
      );
    });

    test('priority talk is restricted to RiderRole.lead and tracks real bytes',
        () {
      final coord = MultiRoomCoordinator();
      coord.joinRoom(roomId: 'r1', name: 'Main');

      expect(
        coord.setPriorityTalk(enabled: true, selfRole: RiderRole.member),
        isFalse,
      );
      expect(coord.priorityTalkActive, isFalse);

      expect(
        coord.setPriorityTalk(enabled: true, selfRole: RiderRole.lead),
        isTrue,
      );
      expect(coord.priorityTalkActive, isTrue);

      coord.recordVoiceStats(
        const VoiceStatsSnapshot(
          bytesSent: 512 * 1024,
          bytesReceived: 512 * 1024,
          audioLevel: 0.2,
          isSpeaking: true,
        ),
      );
      expect(coord.totalDataMb, closeTo(1.0, 0.01));
    });
  });
}
