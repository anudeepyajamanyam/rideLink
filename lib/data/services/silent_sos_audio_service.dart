import 'package:flutter/services.dart';

class SilentSosRecording {
  const SilentSosRecording({
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  final String path;
  final String fileName;
  final int sizeBytes;
  final DateTime modifiedAt;

  factory SilentSosRecording.fromMap(Map<dynamic, dynamic> map) {
    final ms = (map['modifiedMillis'] as num?)?.toInt() ?? 0;
    return SilentSosRecording(
      path: map['path']?.toString() ?? '',
      fileName: map['fileName']?.toString() ?? 'recording.m4a',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }
}

/// Records a short local-only audio clip during a Silent SOS trigger.
///
/// Privacy guarantees:
/// - Requires explicit [consentGranted] (separate opt-in, default OFF).
/// - Clips are saved strictly in app-private storage (`filesDir/silent_sos/`).
/// - Clips are never uploaded automatically without explicit user action.
abstract class SilentSosAudioService {
  Future<String?> startRecording({
    required bool consentGranted,
    int maxSeconds = 30,
  });

  Future<String?> stopRecording();

  Future<List<SilentSosRecording>> listRecordings();

  Future<bool> deleteRecording(String path);
}

class AndroidSilentSosAudioService implements SilentSosAudioService {
  AndroidSilentSosAudioService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('app.alongside.mobile/audio');

  static const String consentExplanation =
      'Only when you turn this on: if Silent SOS is triggered, Alongside may record up to 30 seconds of ambient audio saved strictly on this device. Nothing is uploaded automatically, and you can review or delete clips anytime.';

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
      final path =
          await _channel.invokeMethod<String>('stopSilentAudioRecording');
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

  @override
  Future<List<SilentSosRecording>> listRecordings() async {
    try {
      final raw = await _channel
          .invokeListMethod<dynamic>('listSilentAudioRecordings');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map(SilentSosRecording.fromMap)
          .toList()
        ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<bool> deleteRecording(String path) async {
    try {
      return await _channel.invokeMethod<bool>(
            'deleteSilentAudioRecording',
            {'path': path},
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

class NoOpSilentSosAudioService implements SilentSosAudioService {
  String? lastRecordedPath;
  final List<SilentSosRecording> _clips = [];

  @override
  Future<String?> startRecording({
    required bool consentGranted,
    int maxSeconds = 30,
  }) async {
    if (!consentGranted) return null;
    lastRecordedPath = '/local/silent_sos/test_clip.m4a';
    _clips.add(SilentSosRecording(
      path: lastRecordedPath!,
      fileName: 'test_clip.m4a',
      sizeBytes: 12000,
      modifiedAt: DateTime.now(),
    ));
    return lastRecordedPath;
  }

  @override
  Future<String?> stopRecording() async => lastRecordedPath;

  @override
  Future<List<SilentSosRecording>> listRecordings() async =>
      List.unmodifiable(_clips);

  @override
  Future<bool> deleteRecording(String path) async {
    final before = _clips.length;
    _clips.removeWhere((c) => c.path == path);
    return _clips.length < before;
  }
}
