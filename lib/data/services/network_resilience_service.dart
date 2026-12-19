import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum NetworkMode {
  auto('Auto'),
  cellular('Cellular'),
  lowBandwidth('Low-BW 2G'),
  localMesh('Local Mesh');

  const NetworkMode(this.label);
  final String label;
}

enum SignalQuality {
  strong('Strong', 4),
  moderate('Fair', 3),
  weak('Weak · Low-BW', 2),
  offline('Offline · Mesh', 1);

  const SignalQuality(this.label, this.bars);
  final String label;
  final int bars;
}

class QuickPingMessage {
  const QuickPingMessage({
    required this.id,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.viaMesh,
    this.isQueued = false,
  });

  final String id;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final bool viaMesh;
  final bool isQueued;
}

/// Monitors network reachability/mode and provides ultra-low-bandwidth
/// UDP multicast/broadcast LAN messaging for hotspot/Wi-Fi Direct local mesh
/// when cellular signal drops in hills, ghats, or rural highways.
class NetworkResilienceService extends ChangeNotifier {
  static const _channel = MethodChannel('com.ridelink.ridelink/audio');
  static const int _meshPort = 45455;

  NetworkMode _selectedMode = NetworkMode.auto;
  NetworkMode get selectedMode => _selectedMode;

  SignalQuality _signalQuality = SignalQuality.strong;
  SignalQuality get signalQuality => _signalQuality;

  bool _isMeshListening = false;
  bool get isMeshListening => _isMeshListening;

  int _estimatedBitrateKbps = 32;
  int get estimatedBitrateKbps => _estimatedBitrateKbps;

  RawDatagramSocket? _udpSocket;
  Timer? _probeTimer;
  final _pingController = StreamController<QuickPingMessage>.broadcast();
  Stream<QuickPingMessage> get incomingPings => _pingController.stream;

  final List<Map<String, dynamic>> _offlineQueue = [];
  int get pendingQueueCount => _offlineQueue.length;

  void startMonitoring() {
    _probeNetwork();
    _probeTimer?.cancel();
    _probeTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      _probeNetwork();
    });
  }

  void setMode(NetworkMode mode) {
    _selectedMode = mode;
    switch (mode) {
      case NetworkMode.auto:
        _probeNetwork();
      case NetworkMode.cellular:
        _signalQuality = SignalQuality.strong;
        _estimatedBitrateKbps = 32;
      case NetworkMode.lowBandwidth:
        _signalQuality = SignalQuality.weak;
        _estimatedBitrateKbps = 10; // Opus DTX ultra-low bitrate
      case NetworkMode.localMesh:
        _signalQuality = SignalQuality.offline;
        _estimatedBitrateKbps = 12;
        startLocalMesh();
    }
    notifyListeners();
  }

  /// Queries Android native ConnectivityManager for current network quality.
  Future<void> _probeNetwork() async {
    if (_selectedMode != NetworkMode.auto) return;
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getNetworkStatus');
      final connected = result?['connected'] as bool? ?? true;
      final isMetered = result?['metered'] as bool? ?? false;
      final downstreamKbps = (result?['downstreamKbps'] as num?)?.toInt() ?? 5000;

      if (!connected) {
        _signalQuality = SignalQuality.offline;
        _estimatedBitrateKbps = 12;
        await startLocalMesh();
      } else if (downstreamKbps < 350 || isMetered && downstreamKbps < 800) {
        _signalQuality = SignalQuality.weak;
        _estimatedBitrateKbps = 10;
      } else if (downstreamKbps < 2000) {
        _signalQuality = SignalQuality.moderate;
        _estimatedBitrateKbps = 20;
      } else {
        _signalQuality = SignalQuality.strong;
        _estimatedBitrateKbps = 32;
      }
      notifyListeners();
    } on PlatformException {
      // Non-Android / emulator fallback: stay responsive.
    } on MissingPluginException {
      // Unit tests / desktop preview.
    }
  }

  /// Starts a lightweight local UDP peer broadcast listener so nearby riders
  /// on a shared phone hotspot or Wi-Fi Direct group can exchange pings &
  /// coordinates even with zero cellular internet.
  Future<void> startLocalMesh() async {
    if (_isMeshListening) return;
    try {
      _udpSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, _meshPort);
      _udpSocket?.broadcastEnabled = true;
      _isMeshListening = true;
      _udpSocket?.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = _udpSocket?.receive();
        if (datagram == null) return;
        final raw = String.fromCharCodes(datagram.data);
        final parts = raw.split('|');
        if (parts.length >= 2) {
          _pingController.add(
            QuickPingMessage(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              senderName: parts[0],
              text: parts.sublist(1).join('|'),
              timestamp: DateTime.now(),
              viaMesh: true,
            ),
          );
        }
      });
      notifyListeners();
    } catch (_) {
      // Socket bind may be restricted in sandboxed tests.
    }
  }

  /// Sends a compact quick-status ping over local mesh UDP broadcast when
  /// offline, or queues it for retry when connectivity resumes.
  Future<bool> broadcastLocalPing({
    required String senderName,
    required String text,
  }) async {
    if (_udpSocket == null) {
      await startLocalMesh();
    }
    try {
      final payload = '$senderName|$text'.codeUnits;
      _udpSocket?.send(
        payload,
        InternetAddress('255.255.255.255'),
        _meshPort,
      );
      return true;
    } catch (_) {
      enqueueOfflineAction({'type': 'ping', 'sender': senderName, 'text': text});
      return false;
    }
  }

  void enqueueOfflineAction(Map<String, dynamic> action) {
    _offlineQueue.add({
      ...action,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    notifyListeners();
  }

  List<Map<String, dynamic>> drainOfflineQueue() {
    if (_offlineQueue.isEmpty) return const [];
    final copy = List<Map<String, dynamic>>.from(_offlineQueue);
    _offlineQueue.clear();
    notifyListeners();
    return copy;
  }

  @override
  void dispose() {
    _probeTimer?.cancel();
    _udpSocket?.close();
    _pingController.close();
    super.dispose();
  }
}
