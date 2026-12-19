import 'package:flutter/services.dart';

abstract class BackgroundRideService {
  Future<bool> startRideForegroundService(String rideName);
  Future<bool> stopRideForegroundService();
  Future<bool> isIgnoringBatteryOptimizations();
  Future<bool> requestBatteryOptimizationExemption();
}

class AndroidBackgroundRideService implements BackgroundRideService {
  static const _channel = MethodChannel('com.ridelink.ridelink/audio');

  @override
  Future<bool> startRideForegroundService(String rideName) async {
    try {
      return await _channel.invokeMethod<bool>(
            'startForegroundRideService',
            {'rideName': rideName},
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> stopRideForegroundService() async {
    try {
      return await _channel.invokeMethod<bool>('stopForegroundRideService') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _channel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  @override
  Future<bool> requestBatteryOptimizationExemption() async {
    try {
      return await _channel.invokeMethod<bool>(
            'requestBatteryOptimizationExemption',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
