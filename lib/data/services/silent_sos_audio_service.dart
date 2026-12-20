import 'package:flutter/services.dart';

/// Records a short local-only audio clip during a Silent SOS trigger.
///
/// Privacy guarantees:
/// - Requires explicit [consentGranted] before recording starts.
/// - Clips are saved strictly in app-private storage (`filesDir/silent_sos/`).
/// - Clips are never uploaded automatically without explicit user action.
abstract class SilentSosAudioService {
  Future<String?> startRecording({
    required bool consentGranted,
    int maxSeconds = 30,
  });

  Future<String?> stopRecording();
}

class AndroidSilentSosAudioService implements SilentSosAudioService {
  AndroidSilentSosAudioService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.ridelink.ridelink/audio');

  static const String consentExplanation =
      'When Silent SOS is triggered, RideLink can record up to 30 seconds of ambient audio stored only on your phone. Nothing is uploaded automatically.';

  final MethodChannel _channel;
  String? _activePath;
  bool get isRecording => _activePath != null;

  @override
  Future<String?> startRecording({
    required bool consentGranted,
    int maxSeconds = 30,
  }) async {
    if (!consentGranted) return null;
    try {
      final path = await _channel.invokeMethod<String>(
        'startSilentAudioRecording',
        {'maxSeconds': maxSeconds.clamp(5, 60)},
      );
      _activePath = path;
      return path;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<String?> stopRecording() async {
    try {
      final path = await _channel.invokeMethod<String>('stopSilentAudioRecording');
      _activePath = null;
      return path;
    } on PlatformException {
      _activePath = null;
      return null;
    } on MissingPluginException {
      _activePath = null;
      return null;
    }
  }
}

class NoOpSilentSosAudioService implements SilentSosAudioService {
  String? lastRecordedPath;

  @override
  Future<String?> startRecording({
    required bool consentGranted,
    int maxSeconds = 30,
  }) async {
    if (!consentGranted) return null;
    lastRecordedPath = '/local/silent_sos/test_clip.m4a';
    return lastRecordedPath;
  }

  @override
  Future<String?> stopRecording() async => lastRecordedPath;
}
