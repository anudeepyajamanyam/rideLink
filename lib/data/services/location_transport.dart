import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

enum LocationConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

class LiveLocationPacket {
  const LiveLocationPacket({
    required this.uid,
    required this.lat,
    required this.lng,
    required this.speedKmh,
    required this.heading,
    required this.timestamp,
  });

  final String uid;
  final double lat;
  final double lng;
  final double speedKmh;
  final double heading;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'lat': lat,
        'lng': lng,
        'speedKmh': speedKmh,
        'heading': heading,
        'ts': timestamp.toIso8601String(),
      };

  factory LiveLocationPacket.fromJson(Map<String, dynamic> map) {
    return LiveLocationPacket(
      uid: map['uid'] as String? ?? '',
      lat: (map['lat'] as num?)?.toDouble() ?? 0,
      lng: (map['lng'] as num?)?.toDouble() ?? 0,
      speedKmh: (map['speedKmh'] as num?)?.toDouble() ?? 0,
      heading: (map['heading'] as num?)?.toDouble() ?? 0,
      timestamp: map['ts'] != null
          ? (DateTime.tryParse(map['ts'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Real-time location transport kept completely OUT of Firestore ride documents.
abstract class LocationTransport {
  Stream<LiveLocationPacket> get incomingLocations;
  LocationConnectionState get connectionState;
  String? get lastError;
  Future<void> connect(String rideId);
  Future<void> publish(LiveLocationPacket packet);
  Future<void> disconnect();
}

/// WebSocket live-location transport with connection state, retry backoff,
/// and surfaced errors (no silent exception swallowing).
class WebSocketLocationTransport implements LocationTransport {
  WebSocketLocationTransport({
    required this.wsBaseUrl,
    this.getAccessToken,
  });

  final String wsBaseUrl;
  final String? Function()? getAccessToken;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _streamSub;
  Timer? _retryTimer;
  String? _rideId;
  int _attempt = 0;
  bool _manualClose = false;

  LocationConnectionState _state = LocationConnectionState.disconnected;
  String? _lastError;

  final _controller = StreamController<LiveLocationPacket>.broadcast();
  final _signalController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get incomingSignals => _signalController.stream;

  void sendSignal(Map<String, dynamic> signal) {
    final ch = _channel;
    if (ch == null || _state != LocationConnectionState.connected) return;
    ch.sink.add(jsonEncode({'kind': 'rtc_signal', ...signal}));
  }

  @override
  Stream<LiveLocationPacket> get incomingLocations => _controller.stream;

  @override
  LocationConnectionState get connectionState => _state;

  @override
  String? get lastError => _lastError;

  @override
  Future<void> connect(String rideId) async {
    _rideId = rideId;
    _manualClose = false;
    if (wsBaseUrl.trim().isEmpty) {
      _state = LocationConnectionState.error;
      _lastError = 'LOCATION_WS_URL is not configured';
      return;
    }

    await _streamSub?.cancel();
    _streamSub = null;
    await _channel?.sink.close();
    _channel = null;

    _state = _attempt == 0
        ? LocationConnectionState.connecting
        : LocationConnectionState.reconnecting;
    try {
      final cleanBase = wsBaseUrl.replaceAll(RegExp(r'/$'), '');
      final token = getAccessToken?.call() ?? '';
      final roomPath = cleanBase.endsWith('/rooms')
          ? '$cleanBase/${Uri.encodeComponent(rideId)}'
          : '$cleanBase?rideId=${Uri.encodeComponent(rideId)}';
      final uri = token.isNotEmpty
          ? Uri.parse(roomPath).replace(
              queryParameters: {
                ...Uri.parse(roomPath).queryParameters,
                'token': token,
              },
            )
          : Uri.parse(roomPath);
      final ch = WebSocketChannel.connect(uri);
      _channel = ch;
      // Wait for actual handshake before resetting backoff so offline errors
      // back off exponentially (1s -> 2s -> ... -> 30s) instead of storming.
      await ch.ready.timeout(const Duration(seconds: 8));
      _state = LocationConnectionState.connected;
      _lastError = null;
      _attempt = 0;

      _streamSub = ch.stream.listen(
        (raw) {
          try {
            final map =
                Map<String, dynamic>.from(jsonDecode(raw.toString()) as Map);
            if (map['kind'] == 'rtc_signal') {
              _signalController.add(map);
              return;
            }
            if (map['kind'] == 'sos_alert' || map['kind'] == 'trip_pin') {
              return;
            }
            _controller.add(LiveLocationPacket.fromJson(map));
          } catch (e) {
            _lastError = 'Malformed room payload: $e';
          }
        },
        onError: (Object error) {
          _lastError = error.toString();
          _scheduleReconnect();
        },
        onDone: () {
          if (!_manualClose) _scheduleReconnect();
        },
      );
    } catch (e) {
      _lastError = e.toString();
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_manualClose || _rideId == null) return;
    _state = LocationConnectionState.reconnecting;
    _retryTimer?.cancel();
    final delaySecs = (1 << _attempt.clamp(0, 5)).clamp(1, 30);
    _attempt++;
    _retryTimer = Timer(Duration(seconds: delaySecs), () {
      final rideId = _rideId;
      if (!_manualClose && rideId != null) {
        connect(rideId);
      }
    });
  }

  @override
  Future<void> publish(LiveLocationPacket packet) async {
    final ch = _channel;
    if (ch == null || _state != LocationConnectionState.connected) {
      _lastError = 'Cannot publish: WebSocket not connected';
      return;
    }
    ch.sink.add(jsonEncode(packet.toJson()));
  }

  @override
  Future<void> disconnect() async {
    _manualClose = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    _rideId = null;
    await _channel?.sink.close();
    _channel = null;
    _state = LocationConnectionState.disconnected;
  }
}

/// Firebase Realtime Database REST transport (zero-VPS alternative to WebSocket).
class FirebaseRtdbLocationTransport implements LocationTransport {
  FirebaseRtdbLocationTransport({
    required this.databaseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String databaseUrl;
  final http.Client _client;
  final _controller = StreamController<LiveLocationPacket>.broadcast();
  Timer? _pollTimer;
  String? _rideId;
  LocationConnectionState _state = LocationConnectionState.disconnected;
  String? _lastError;

  @override
  Stream<LiveLocationPacket> get incomingLocations => _controller.stream;

  @override
  LocationConnectionState get connectionState => _state;

  @override
  String? get lastError => _lastError;

  @override
  Future<void> connect(String rideId) async {
    _rideId = rideId;
    if (databaseUrl.trim().isEmpty) {
      _state = LocationConnectionState.error;
      _lastError = 'FIREBASE_RTDB_URL is not configured';
      return;
    }
    _state = LocationConnectionState.connected;
    _lastError = null;
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _poll());
  }

  Future<void> _poll() async {
    final rideId = _rideId;
    if (rideId == null) return;
    try {
      final clean = databaseUrl.replaceAll(RegExp(r'/$'), '');
      final resp = await _client.get(Uri.parse('$clean/live_locations/$rideId.json'));
      if (resp.statusCode != 200) {
        _lastError = 'RTDB poll HTTP ${resp.statusCode}';
        _state = LocationConnectionState.error;
        return;
      }
      _state = LocationConnectionState.connected;
      final decoded = jsonDecode(resp.body);
      if (decoded is Map) {
        for (final entry in decoded.values) {
          if (entry is Map) {
            _controller.add(
              LiveLocationPacket.fromJson(Map<String, dynamic>.from(entry)),
            );
          }
        }
      }
    } catch (e) {
      _lastError = e.toString();
      _state = LocationConnectionState.reconnecting;
    }
  }

  @override
  Future<void> publish(LiveLocationPacket packet) async {
    final rideId = _rideId;
    if (rideId == null || databaseUrl.trim().isEmpty) return;
    try {
      final clean = databaseUrl.replaceAll(RegExp(r'/$'), '');
      final resp = await _client.put(
        Uri.parse('$clean/live_locations/$rideId/${packet.uid}.json'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(packet.toJson()),
      );
      if (resp.statusCode >= 300) {
        _lastError = 'RTDB write HTTP ${resp.statusCode}';
      } else {
        _state = LocationConnectionState.connected;
      }
    } catch (e) {
      _lastError = e.toString();
      _state = LocationConnectionState.reconnecting;
    }
  }

  @override
  Future<void> disconnect() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _rideId = null;
    _state = LocationConnectionState.disconnected;
  }
}

class DemoLocationTransport implements LocationTransport {
  final _controller = StreamController<LiveLocationPacket>.broadcast();
  final List<LiveLocationPacket> publishedPackets = [];
  LocationConnectionState _state = LocationConnectionState.disconnected;

  @override
  Stream<LiveLocationPacket> get incomingLocations => _controller.stream;

  @override
  LocationConnectionState get connectionState => _state;

  @override
  String? get lastError => null;

  @override
  Future<void> connect(String rideId) async {
    _state = LocationConnectionState.connected;
  }

  @override
  Future<void> publish(LiveLocationPacket packet) async {
    publishedPackets.add(packet);
    _controller.add(packet);
  }

  @override
  Future<void> disconnect() async {
    _state = LocationConnectionState.disconnected;
  }
}
