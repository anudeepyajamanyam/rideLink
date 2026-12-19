import 'package:flutter_tts/flutter_tts.dart';

abstract class VoiceCueService {
  Future<void> speakCue(String text);
}

class TtsVoiceCueService implements VoiceCueService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;

  @override
  Future<void> speakCue(String text) async {
    try {
      if (!_initialized) {
        await _tts.setLanguage('en-IN');
        await _tts.setSpeechRate(0.5);
        _initialized = true;
      }
      await _tts.speak(text);
    } catch (_) {
      // Safe no-op in headless tests.
    }
  }
}

class DemoVoiceCueService implements VoiceCueService {
  final List<String> spokenCues = [];

  @override
  Future<void> speakCue(String text) async {
    spokenCues.add(text);
  }
}
