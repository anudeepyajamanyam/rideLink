import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/services/audio_sharing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AndroidAudioSharingService', () {
    test('ducks music when voice is active and restores when silent', () async {
      final service = AndroidAudioSharingService();
      expect(service.state.multitaskingEnabled, isTrue);
      expect(service.state.autoDuckEnabled, isTrue);
      expect(service.state.isCurrentlyDucked, isFalse);

      await service.onVoiceActivityChanged(true);
      expect(service.state.isCurrentlyDucked, isTrue);

      await service.onVoiceActivityChanged(false);
      expect(service.state.isCurrentlyDucked, isFalse);
    });

    test('clamps duck percent and clears ducking when autoDuck disabled', () async {
      final service = AndroidAudioSharingService();
      await service.onVoiceActivityChanged(true);
      expect(service.state.isCurrentlyDucked, isTrue);

      await service.setAutoDuck(false, duckPercent: 5);
      expect(service.state.duckPercent, 10);
      expect(service.state.isCurrentlyDucked, isFalse);
    });

    test('enabling Pack DJ audio share ensures multitasking is enabled', () async {
      final service = AndroidAudioSharingService();
      await service.setMultitasking(false);
      expect(service.state.multitaskingEnabled, isFalse);

      await service.setShareWithPack(
        true,
        djName: 'Anudeep',
        vibeLabel: 'Bollywood Beats',
      );
      expect(service.state.multitaskingEnabled, isTrue);
      expect(service.state.shareWithPack, isTrue);
      expect(service.state.djName, 'Anudeep');
      expect(service.state.sharedVibeLabel, 'Bollywood Beats');
    });
  });
}
