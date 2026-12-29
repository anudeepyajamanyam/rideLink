import 'dart:collection';
import 'package:flutter_tts/flutter_tts.dart';

/// Speaks incoming Alongside group alerts directly into the rider's
/// connected Bluetooth helmet headset or active phone speaker stream
/// using a FIFO queue so back-to-back safety alerts aren't cut off.
class VoiceAnnouncerService {
  VoiceAnnouncerService({FlutterTts? tts, this.enableTtsEngine = true})
      : _tts = tts;

  FlutterTts? _tts;
  final bool enableTtsEngine;
  bool _initialized = false;
  bool _isDraining = false;
  final Queue<String> _queue = Queue<String>();
  final List<String> spokenHistory = [];

  Future<void> _ensureReady() async {
    if (_initialized) return;
    _tts ??= FlutterTts();
    try {
      await _tts!.setLanguage('en-IN');
      await _tts!.setSpeechRate(0.5);
      await _tts!.setVolume(1.0);
      await _tts!.setPitch(1.0);
      await _tts!.awaitSpeakCompletion(true);
    } catch (_) {
      // Safe no-op in headless widget/unit tests.
    }
    _initialized = true;
  }

  Future<void> announceAllGood(String riderName) async {
    await speak('$riderName says: All good.');
  }

  Future<void> announceFuelStop({
    required String riderName,
    required String placeName,
    required String distanceLabel,
  }) async {
    await speak(
      '$riderName needs fuel. Stopping at $placeName, $distanceLabel away.',
    );
  }

  Future<void> announcePitStop({
    required String riderName,
    required String placeName,
    required String distanceLabel,
  }) async {
    await speak(
      '$riderName requested a pit stop at $placeName, $distanceLabel away.',
    );
  }

  Future<void> speak(String text) async {
    spokenHistory.add(text);
    if (!enableTtsEngine) return;
    _queue.add(text);
    if (_isDraining) return;
    _isDraining = true;
    try {
      await _ensureReady();
      while (_queue.isNotEmpty) {
        final next = _queue.removeFirst();
        await _tts?.speak(next);
      }
    } catch (_) {
      // Safe no-op on desktop/test hosts without TTS engine.
    } finally {
      _isDraining = false;
    }
  }
}
