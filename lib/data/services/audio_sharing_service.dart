import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AudioSharingState {
  const AudioSharingState({
    this.multitaskingEnabled = true,
    this.autoDuckEnabled = true,
    this.duckPercent = 25,
    this.shareWithPack = false,
    this.sharedVibeLabel = 'Highway Cruise',
    this.isMusicActive = false,
    this.isCurrentlyDucked = false,
    this.djName,
  });

  final bool multitaskingEnabled;
  final bool autoDuckEnabled;
  final int duckPercent;
  final bool shareWithPack;
  final String sharedVibeLabel;
  final bool isMusicActive;
  final bool isCurrentlyDucked;
  final String? djName;

  AudioSharingState copyWith({
    bool? multitaskingEnabled,
    bool? autoDuckEnabled,
    int? duckPercent,
    bool? shareWithPack,
    String? sharedVibeLabel,
    bool? isMusicActive,
    bool? isCurrentlyDucked,
    String? djName,
    bool clearDj = false,
  }) {
    return AudioSharingState(
      multitaskingEnabled: multitaskingEnabled ?? this.multitaskingEnabled,
      autoDuckEnabled: autoDuckEnabled ?? this.autoDuckEnabled,
      duckPercent: duckPercent ?? this.duckPercent,
      shareWithPack: shareWithPack ?? this.shareWithPack,
      sharedVibeLabel: sharedVibeLabel ?? this.sharedVibeLabel,
      isMusicActive: isMusicActive ?? this.isMusicActive,
      isCurrentlyDucked: isCurrentlyDucked ?? this.isCurrentlyDucked,
      djName: clearDj ? null : (djName ?? this.djName),
    );
  }
}

/// Interface for Audio Multitasking (talk + music together), auto-ducking
/// while speaking on intercom, and Pack Music Sharing.
abstract interface class AudioSharingService extends ChangeNotifier {
  AudioSharingState get state;

  Future<void> setMultitasking(bool enabled);
  Future<void> setAutoDuck(bool enabled, {int? duckPercent});
  Future<void> setShareWithPack(bool enabled, {String? djName, String? vibeLabel});
  Future<void> onVoiceActivityChanged(bool someoneSpeaking);
  Future<bool> sendMediaAction(String action);
  Future<void> refreshMediaState();
}

class AndroidAudioSharingService extends ChangeNotifier
    implements AudioSharingService {
  static const _channel = MethodChannel('com.ridelink.ridelink/audio');

  AudioSharingState _state = const AudioSharingState();

  @override
  AudioSharingState get state => _state;

  @override
  Future<void> setMultitasking(bool enabled) async {
    _state = _state.copyWith(
      multitaskingEnabled: enabled,
      isCurrentlyDucked: enabled ? _state.isCurrentlyDucked : false,
    );
    notifyListeners();
    try {
      await _channel.invokeMethod<bool>(
        'setAudioMultitasking',
        {'enable': enabled},
      );
    } on PlatformException {
      // Fallback safely on unsupported platforms/emulators.
    } on MissingPluginException {
      // Ignore in widget/unit tests.
    }
  }

  @override
  Future<void> setAutoDuck(bool enabled, {int? duckPercent}) async {
    final nextPercent = (duckPercent ?? _state.duckPercent).clamp(10, 80);
    _state = _state.copyWith(
      autoDuckEnabled: enabled,
      duckPercent: nextPercent,
      isCurrentlyDucked: enabled ? _state.isCurrentlyDucked : false,
    );
    notifyListeners();
    if (!enabled) {
      await _invokeDuck(false, nextPercent);
    }
  }

  @override
  Future<void> setShareWithPack(
    bool enabled, {
    String? djName,
    String? vibeLabel,
  }) async {
    _state = _state.copyWith(
      shareWithPack: enabled,
      sharedVibeLabel: vibeLabel ?? _state.sharedVibeLabel,
      djName: enabled ? (djName ?? 'You') : null,
      clearDj: !enabled,
    );
    if (enabled && !_state.multitaskingEnabled) {
      await setMultitasking(true);
    }
    notifyListeners();
  }

  @override
  Future<void> onVoiceActivityChanged(bool someoneSpeaking) async {
    final shouldDuck =
        _state.multitaskingEnabled && _state.autoDuckEnabled && someoneSpeaking;
    if (shouldDuck == _state.isCurrentlyDucked) return;

    _state = _state.copyWith(isCurrentlyDucked: shouldDuck);
    notifyListeners();
    await _invokeDuck(shouldDuck, _state.duckPercent);
  }

  Future<void> _invokeDuck(bool duck, int duckPercent) async {
    try {
      await _channel.invokeMethod<bool>(
        'setMusicDucking',
        {'duck': duck, 'duckPercent': duckPercent},
      );
    } on PlatformException {
      // Ignore if stream adjustment is blocked.
    } on MissingPluginException {
      // Ignore in tests.
    }
  }

  @override
  Future<bool> sendMediaAction(String action) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'sendMediaKey',
        {'action': action},
      );
      await Future<void>.delayed(const Duration(milliseconds: 180));
      await refreshMediaState();
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      if (action == 'play_pause') {
        _state = _state.copyWith(isMusicActive: !_state.isMusicActive);
        notifyListeners();
      }
      return true;
    }
  }

  @override
  Future<void> refreshMediaState() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getMediaPlaybackState',
      );
      if (raw == null) return;
      _state = _state.copyWith(
        isMusicActive: raw['isMusicActive'] as bool? ?? _state.isMusicActive,
        isCurrentlyDucked:
            raw['isDucked'] as bool? ?? _state.isCurrentlyDucked,
      );
      notifyListeners();
    } on PlatformException {
      // Ignore on unsupported hosts.
    } on MissingPluginException {
      // Ignore in tests.
    }
  }
}
