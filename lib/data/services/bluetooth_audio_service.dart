import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/models/headset_device.dart';

class BluetoothAudioService {
  static const _channel = MethodChannel('com.ridelink.ridelink/audio');

  Future<bool> requestBluetoothAndMicPermissions() async {
    final statuses = await [
      Permission.microphone,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();

    final micGranted = statuses[Permission.microphone]?.isGranted ?? false;
    return micGranted;
  }

  /// Queries Android AudioManager / BluetoothProfile for already-paired & connected
  /// helmet intercoms (Sena, Cardo, FreedConn, BluArmor, generic BT headsets).
  Future<List<HeadsetDevice>> getConnectedHeadsets() async {
    try {
      final rawList = await _channel.invokeMethod<List<dynamic>>('getConnectedHeadsets');
      if (rawList == null) return const [];
      return rawList.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        final name = map['name'] as String? ?? 'Bluetooth Intercom';
        final type = map['type'] as String? ?? 'HFP Intercom';
        final connected = map['isConnected'] as bool? ?? !type.contains('Paired');
        return HeadsetDevice(
          id: map['id'] as String? ?? name,
          name: name,
          type: type,
          brandHint: HeadsetDevice.detectBrandHint(name),
          isSco: map['isSco'] as bool? ?? true,
          isConnected: connected,
          isPaired: true,
        );
      }).toList();
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  /// Scans nearby BLE devices (e.g. Cardo / Sena / BLE intercoms in pairing/beacon mode).
  Future<List<HeadsetDevice>> scanNearbyIntercoms({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final discovered = <String, HeadsetDevice>{};
    StreamSubscription<List<ScanResult>>? sub;
    try {
      sub = FlutterBluePlus.scanResults.listen((results) {
        for (final r in results) {
          final name = r.device.platformName.trim();
          if (name.isEmpty) continue;
          discovered[r.device.remoteId.str] = HeadsetDevice(
            id: r.device.remoteId.str,
            name: name,
            type: 'BLE Intercom',
            brandHint: HeadsetDevice.detectBrandHint(name),
            isSco: true,
            isConnected: false,
          );
        }
      });

      await FlutterBluePlus.startScan(timeout: timeout);
      await Future<void>.delayed(timeout);
      await FlutterBluePlus.stopScan();
    } catch (_) {
      // Bluetooth adapter may be off on emulator or unsupported desktop host.
    } finally {
      await sub?.cancel();
    }
    return discovered.values.toList();
  }

  /// Routes Android voice communication audio (SCO / BLE Headset) to the paired intercom.
  Future<bool> routeVoiceToBluetooth(bool enable) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'routeToBluetooth',
        {'enable': enable},
      );
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens Android Bluetooth settings so the user can pair their helmet intercom.
  Future<bool> openBluetoothSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openBluetoothSettings') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
