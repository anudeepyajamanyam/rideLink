import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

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

/// Real-time location transport kept completely OUT of Firestore.
abstract class LocationTransport {
  Stream<LiveLocationPacket> get incomingLocations;
  Future<void> connect(String rideId);
  Future<void> publish(LiveLocationPacket packet);
  Future<void> disconnect();
}

class WebSocketLocationTransport implements LocationTransport {
  WebSocketLocationTransport({this.wsBaseUrl = 'wss://loc.ridelink.app'});

  final String wsBaseUrl;
  WebSocketChannel? _channel;
  final _controller = StreamController<LiveLocationPacket>.broadcast();

  @override
  Stream<LiveLocationPacket> get incomingLocations => _controller.stream;

  @override
  Future<void> connect(String rideId) async {
    try {
      _channel = WebSocketChannel.connect(Uri.parse('$wsBaseUrl?rideId=$rideId'));
      _channel?.stream.listen((raw) {
        try {
          final map = Map<String, dynamic>.from(jsonDecode(raw.toString()) as Map);
          _controller.add(LiveLocationPacket.fromJson(map));
        } catch (_) {}
      });
    } catch (_) {}
  }

  @override
  Future<void> publish(LiveLocationPacket packet) async {
    _channel?.sink.add(jsonEncode(packet.toJson()));
  }

  @override
  Future<void> disconnect() async {
    await _channel?.sink.close();
    _channel = null;
  }
}

class DemoLocationTransport implements LocationTransport {
  final _controller = StreamController<LiveLocationPacket>.broadcast();
  final List<LiveLocationPacket> publishedPackets = [];

  @override
  Stream<LiveLocationPacket> get incomingLocations => _controller.stream;

  @override
  Future<void> connect(String rideId) async {}

  @override
  Future<void> publish(LiveLocationPacket packet) async {
    publishedPackets.add(packet);
    _controller.add(packet);
  }

  @override
  Future<void> disconnect() async {}
}
