import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:alongside/data/repositories/api_ride_repository.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/data/services/location_service.dart';
import 'package:alongside/data/services/location_transport.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/ride_pin.dart';
import 'package:alongside/ui/features/intercom/models/intercom_prototype_state.dart';
import 'package:alongside/ui/features/tracking/view_models/tracking_view_model.dart';

class _FakeLocationTransport implements LocationTransport {
  final _ctrl = StreamController<LiveLocationPacket>.broadcast();
  final List<String> connectedRooms = [];
  bool disconnected = false;
  LocationConnectionState _state = LocationConnectionState.disconnected;

  void emitPacket(LiveLocationPacket pkt) => _ctrl.add(pkt);

  @override
  LocationConnectionState get connectionState => _state;

  @override
  String? get lastError => null;

  @override
  Stream<LiveLocationPacket> get incomingLocations => _ctrl.stream;

  @override
  Future<void> connect(String rideId) async {
    connectedRooms.add(rideId);
    _state = LocationConnectionState.connected;
  }

  @override
  Future<void> disconnect() async {
    disconnected = true;
    _state = LocationConnectionState.disconnected;
  }

  @override
  Future<void> publish(LiveLocationPacket packet) async {}

  void dispose() => _ctrl.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 3 — Live Multi-User Features', () {
    test('TrackingViewModel connects WS on room join and receives incomingLocations (F-06)', () async {
      final repo = LocalRideRepository();
      final transport = _FakeLocationTransport();
      final vm = TrackingViewModel(
        rideRepository: repo,
        locationService: LocationService(),
        sosService: DemoSosService(),
        emergencyCardRepository: InMemoryEmergencyCardRepository(),
        locationTransport: transport,
      );
      addTearDown(() {
        vm.dispose();
        transport.dispose();
      });

      final group = await repo.createRideGroup(
        groupName: 'Live Crew',
        riderName: 'Lead',
        bikeName: 'Bike',
        intercomBrand: 'Phone',
      );
      await Future<void>.delayed(Duration.zero);

      expect(transport.connectedRooms, contains(group.code));

      transport.emitPacket(
        LiveLocationPacket(
          uid: 'peer_99',
          lat: 13.05,
          lng: 77.65,
          speedKmh: 62,
          heading: 180,
          timestamp: DateTime.now(),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final peer = vm.members.where((m) => m.uid == 'peer_99').firstOrNull;
      expect(peer, isNotNull);
      expect(peer!.lat, 13.05);
      expect(peer.speedKmh, 62);
    });

    test('WebRtcIntercomService ignores self-echo and signals for other peers (F-07)', () async {
      final service = WebRtcIntercomService();
      // Should return early without trying to create RTCPeerConnection (which would fail headless).
      await service.handleSignal('ride1', 'self_uid', {
        'fromUid': 'self_uid',
        'type': 'offer',
        'sdp': {'type': 'offer', 'sdp': 'v=0'},
      });
      await service.handleSignal('ride1', 'self_uid', {
        'fromUid': 'peer_a',
        'toUid': 'peer_b',
        'type': 'offer',
        'sdp': {'type': 'offer', 'sdp': 'v=0'},
      });
      // Reaching here cleanly with no exception confirms both filters ran before _getOrCreatePeer.
      expect(service.isInRoom, isFalse);
      service.dispose();
    });

    test('IntercomPrototypeController.setBanner does not fabricate dataUsedMb (F-15)', () {
      final proto = IntercomPrototypeController();
      addTearDown(proto.dispose);
      final before = proto.dataUsedMb;
      proto.setBanner('Turn left in 200m');
      proto.setBanner('Fuel stop ahead');
      expect(proto.dataUsedMb, before);
      proto.setRealDataUsedMb(1.4);
      expect(proto.dataUsedMb, 1.4);
    });

    test('ApiRideRepository.addPin posts to /v1/trips/{id}/pins (F-08)', () async {
      String? postedPath;
      Map<String, dynamic>? postedBody;
      final repo = ApiRideRepository(
        apiBaseUrl: 'https://api.example.com',
        getAccessToken: () => 'jwt',
        getUserId: () => 'u1',
        client: MockClient((req) async {
          postedPath = req.url.path;
          postedBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"id":"p1"}', 201);
        }),
      );
      addTearDown(repo.dispose);

      await repo.addPin(
        'trip_42',
        RidePin(
          id: 'local_p1',
          type: RidePinType.fuel,
          label: 'HP Petrol',
          lat: 12.98,
          lng: 77.60,
          createdBy: 'u1',
          createdByName: 'Lead',
          createdAt: DateTime.now(),
        ),
      );
      expect(postedPath, '/v1/trips/trip_42/pins');
      expect(postedBody?['pin_type'], 'fuel');
      expect(postedBody?['label'], 'HP Petrol');
    });
  });
}
