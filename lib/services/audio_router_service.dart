import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CockpitAudioMode {
  bluetoothHeadset('Bluetooth Headset'),
  phoneSpeaker('Phone Speaker');

  const CockpitAudioMode(this.label);
  final String label;
}

class SavedHeadsetGear {
  const SavedHeadsetGear({
    required this.name,
    required this.brand,
    this.address = '',
  });

  final String name;
  final String brand;
  final String address;
}

/// Manages Bluetooth SCO / BLE helmet routing, Phone Speaker fallback, and
/// persisted headset gear in SharedPreferences via com.ridercomms/audio_router.
class AudioRouterService extends ChangeNotifier {
  static const _channel = MethodChannel('com.ridercomms/audio_router');
  static const _keyHeadsetName = 'ridercomms_saved_headset_name';
  static const _keyHeadsetBrand = 'ridercomms_saved_headset_brand';
  static const _keyHeadsetAddr = 'ridercomms_saved_headset_addr';
  static const _keyAudioMode = 'ridercomms_audio_mode';
  static const _keyOpenMicPref = 'ridercomms_open_mic_pref';

  SavedHeadsetGear? _savedHeadset;
  SavedHeadsetGear? get savedHeadset => _savedHeadset;

  CockpitAudioMode _audioMode = CockpitAudioMode.bluetoothHeadset;
  CockpitAudioMode get audioMode => _audioMode;

  bool _isScoRouted = false;
  bool get isScoRouted => _isScoRouted;

  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_keyHeadsetName);
      final brand = prefs.getString(_keyHeadsetBrand);
      final addr = prefs.getString(_keyHeadsetAddr) ?? '';
      if (name != null && name.isNotEmpty) {
        _savedHeadset = SavedHeadsetGear(
          name: name,
          brand: brand ?? 'Bluetooth Intercom',
          address: addr,
        );
      }
      final modeName = prefs.getString(_keyAudioMode);
      if (modeName == CockpitAudioMode.phoneSpeaker.name) {
        _audioMode = CockpitAudioMode.phoneSpeaker;
      } else {
        _audioMode = CockpitAudioMode.bluetoothHeadset;
      }
      notifyListeners();
    } catch (_) {
      // Safe fallback in headless tests.
    }
  }

  Future<bool> loadOpenMicPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyOpenMicPref) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveOpenMicPreference(bool openMic) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyOpenMicPref, openMic);
    } catch (_) {}
  }

  Future<void> saveHeadset(SavedHeadsetGear gear) async {
    _savedHeadset = gear;
    _audioMode = CockpitAudioMode.bluetoothHeadset;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyHeadsetName, gear.name);
      await prefs.setString(_keyHeadsetBrand, gear.brand);
      await prefs.setString(_keyHeadsetAddr, gear.address);
      await prefs.setString(_keyAudioMode, _audioMode.name);
    } catch (_) {}
    await routeToBluetooth(true);
  }

  Future<void> clearSavedHeadset() async {
    _savedHeadset = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyHeadsetName);
      await prefs.remove(_keyHeadsetBrand);
      await prefs.remove(_keyHeadsetAddr);
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> detectConnectedBluetoothHeadsets() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getConnectedHeadsets');
      if (raw == null) return const [];
      return raw
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<bool> routeToBluetooth(bool enable) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'routeToBluetooth',
        {'enable': enable},
      );
      _isScoRouted = ok ?? false;
      if (enable) {
        _audioMode = CockpitAudioMode.bluetoothHeadset;
        await _persistMode();
      }
      notifyListeners();
      return _isScoRouted;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      _isScoRouted = enable;
      notifyListeners();
      return enable;
    }
  }

  Future<bool> setSpeakerphoneOn(bool enable) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setSpeakerphoneOn',
        {'enable': enable},
      );
      _audioMode = enable
          ? CockpitAudioMode.phoneSpeaker
          : CockpitAudioMode.bluetoothHeadset;
      if (!enable) {
        await routeToBluetooth(true);
      } else {
        _isScoRouted = false;
      }
      await _persistMode();
      notifyListeners();
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      _audioMode = enable
          ? CockpitAudioMode.phoneSpeaker
          : CockpitAudioMode.bluetoothHeadset;
      notifyListeners();
      return true;
    }
  }

  Future<void> toggleAudioMode() async {
    final nextSpeaker = _audioMode == CockpitAudioMode.bluetoothHeadset;
    await setSpeakerphoneOn(nextSpeaker);
  }

  Future<bool> openBluetoothSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openBluetoothSettings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> _persistMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyAudioMode, _audioMode.name);
    } catch (_) {}
  }
}
