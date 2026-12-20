import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/services/turn_credential_client.dart';
import 'package:alongside/data/services/voice_transport.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';

void main() {
  group('Phase 2 voice resilience, ephemeral TURN & VAD', () {
    test('VadDetector applies threshold and hangover before clearing speaking',
        () {
      final vad = VadDetector(
        threshold: 0.05,
        hangover: const Duration(milliseconds: 500),
      );
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);

      expect(vad.processLevel(0.01, t0), isFalse);
      expect(vad.isSpeaking, isFalse);

      expect(
        vad.processLevel(0.12, t0.add(const Duration(milliseconds: 100))),
        isTrue,
      );
      expect(vad.isSpeaking, isTrue);

      expect(
        vad.processLevel(0.01, t0.add(const Duration(milliseconds: 350))),
        isFalse,
      );
      expect(vad.isSpeaking, isTrue);

      expect(
        vad.processLevel(0.01, t0.add(const Duration(milliseconds: 650))),
        isTrue,
      );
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

    test('buildIceConfig accepts valid ephemeral TURN creds and rejects expired ones',
        () {
      final valid = EphemeralTurnCredentials(
        urls: const ['turn:1.2.3.4:3478'],
        username: '1893456000:u1',
        credential: 'hmac_sig',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
      final cfg = WebRtcIntercomService.buildIceConfig(ephemeralTurn: valid);
      final servers = cfg['iceServers'] as List;
      expect(servers.length, 3);
      expect(servers.last['username'], '1893456000:u1');

      final expired = EphemeralTurnCredentials(
        urls: const ['turn:1.2.3.4:3478'],
        username: 'old:u1',
        credential: 'old_sig',
        expiresAt: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      final cfgExpired = WebRtcIntercomService.buildIceConfig(ephemeralTurn: expired);
      expect((cfgExpired['iceServers'] as List).length, 2);
    });

    test('large groups show clear LiveKit coming soon message when flag is off',
        () {
      expect(largeGroupWarning(riderCount: 4, enableLiveKit: false), isNull);
      expect(
        largeGroupWarning(riderCount: 5, enableLiveKit: false),
        'Large groups need LiveKit, coming soon',
      );
      expect(largeGroupWarning(riderCount: 8, enableLiveKit: true), isNull);
    });
  });
}
