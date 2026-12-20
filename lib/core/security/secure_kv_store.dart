import 'package:flutter/services.dart';

/// Encrypted key-value store backed by Android Keystore (AES-256-GCM) via
/// MethodChannel. Falls back to an in-memory map on non-Android/test hosts.
abstract class SecureKvStore {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
}

class AndroidSecureKvStore implements SecureKvStore {
  static const _channel = MethodChannel('com.ridelink.ridelink/audio');

  @override
  Future<void> write(String key, String value) async {
    try {
      await _channel.invokeMethod<bool>('secureWrite', {
        'key': key,
        'value': value,
      });
    } on PlatformException {
      // Surface failure to callers only if needed; avoid crashing in background.
    } on MissingPluginException {
      // Non-Android host / unit test.
    }
  }

  @override
  Future<String?> read(String key) async {
    try {
      return await _channel.invokeMethod<String>('secureRead', {'key': key});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _channel.invokeMethod<bool>('secureDelete', {'key': key});
    } on PlatformException {
      // Ignore missing key.
    } on MissingPluginException {
      // Non-Android host / unit test.
    }
  }
}

class InMemorySecureKvStore implements SecureKvStore {
  final Map<String, String> _data = {};

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
