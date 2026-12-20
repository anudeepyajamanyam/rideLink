import 'package:flutter_test/flutter_test.dart';
import 'package:ridelink/data/services/voice_transport.dart';
import 'package:ridelink/data/services/webrtc_intercom_service.dart';

void main() {
  group('Phase 2 voice resilience & VAD', () {
    test('VadDetector applies threshold and hangover before clearing speaking',
        () {
      final vad = VadDetector(
        threshold: 0.05,
        hangover: const Duration(milliseconds: 500),
      );
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);

      expect(vad.processLevel(0.01, t0), isFalse);
      expect(vad.isSpeaking, isFalse);

      // Voice crosses threshold
      expect(vad.processLevel(0.12, t0.add(const Duration(milliseconds: 100))),
          isTrue);
      expect(vad.isSpeaking, isTrue);

      // Brief silence within hangover keeps speaking true
      expect(vad.processLevel(0.01, t0.add(const Duration(milliseconds: 350))),
          isFalse);
      expect(vad.isSpeaking, isTrue);

      // Past hangover clears speaking
      expect(vad.processLevel(0.01, t0.add(const Duration(milliseconds: 650))),
          isTrue);
      expect(vad.isSpeaking, isFalse);
    });

    test('ReconnectBackoff grows exponentially and caps at maxSeconds', () {
      const backoff = ReconnectBackoff(initialSeconds: 1, maxSeconds: 30);
      expect(backoff.delayForAttempt(0).inSeconds, 1);
      expect(backoff.delayForAttempt(1).inSeconds, 2);
      expect(backoff.delayForAttempt(2).inSeconds, 4);
      expect(backoff.delayForAttempt(3).inSeconds, 8);
      expect(backoff.delayForAttempt(5).inSeconds, 30);
      expect(backoff.delayForAttempt(10).inSeconds, 30);
    });

    test('buildIceConfig includes TURN entry only when configured', () {
      final stunOnly = WebRtcIntercomService.buildIceConfig();
      expect((stunOnly['iceServers'] as List).length, 2);

      final withTurn = WebRtcIntercomService.buildIceConfig(
        turnServerUrl: 'turn:1.2.3.4:3478',
        turnUsername: 'ridelink',
        turnCredential: 'secret',
      );
      final servers = withTurn['iceServers'] as List;
      expect(servers.length, 3);
      expect(servers.last['urls'], 'turn:1.2.3.4:3478');
      expect(servers.last['username'], 'ridelink');
    });

    test('chooseVoiceTransportKind selects LiveKit SFU only for 5+ configured',
        () {
      expect(
        chooseVoiceTransportKind(riderCount: 4, liveKitConfigured: true),
        VoiceTransportKind.p2pMesh,
      );
      expect(
        chooseVoiceTransportKind(riderCount: 6, liveKitConfigured: false),
        VoiceTransportKind.p2pMesh,
      );
      expect(
        chooseVoiceTransportKind(riderCount: 6, liveKitConfigured: true),
        VoiceTransportKind.liveKitSfu,
      );
    });
  });
}
