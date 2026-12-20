import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/services/location_transport.dart';
import 'package:alongside/data/services/voice_cue_service.dart';
import 'package:alongside/data/services/voice_transport.dart';

void main() {
  group('AdaptiveVoiceRouter', () {
    test('uses P2P for <= 5 riders and LiveKit SFU for > 5 riders', () {
      final router = AdaptiveVoiceRouter();
      expect(router.selectForGroupSize(4).mode, VoiceTransportMode.p2pWebRtc);
      expect(router.selectForGroupSize(5).mode, VoiceTransportMode.p2pWebRtc);
      expect(router.selectForGroupSize(6).mode, VoiceTransportMode.liveKitSfu);
    });
  });

  group('DemoLocationTransport & VoiceCueService', () {
    test('publishes live location packet without touching Firestore', () async {
      final loc = DemoLocationTransport();
      await loc.connect('ride_1');
      final packet = LiveLocationPacket(
        uid: 'u1',
        lat: 13.2,
        lng: 77.7,
        speedKmh: 65,
        heading: 10,
        timestamp: DateTime(2026, 12, 19),
      );
      await loc.publish(packet);
      expect(loc.publishedPackets.length, 1);
      expect(loc.publishedPackets.first.speedKmh, 65);
    });

    test('records TTS audio cues', () async {
      final tts = DemoVoiceCueService();
      await tts.speakCue('Rider Arjun dropped back');
      expect(tts.spokenCues, ['Rider Arjun dropped back']);
    });
  });
}
