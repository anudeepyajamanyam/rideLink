import 'dart:convert';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/repositories/api_ride_repository.dart';
import 'package:alongside/data/services/garage_repository.dart';
import 'package:alongside/data/services/offline_map_service.dart';
import 'package:alongside/data/services/scheduled_rides_repository.dart';
import 'package:alongside/data/services/turn_credential_client.dart';
import 'package:alongside/domain/models/garage_item.dart';
import 'package:alongside/services/voice_announcer_service.dart';
import 'package:alongside/ui/core/vehicle_artwork.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('Phase 4: EncryptedGarageRepository CRUD & scheduled rides persistence', () {
    test('adds and deletes documents, reminders, fuel logs and persists scheduled rides', () async {
      final store = InMemorySecureKvStore();
      final repo = EncryptedGarageRepository(store: store);
      await repo.load();
      expect(repo.documents, isEmpty);
      expect(repo.reminders, isEmpty);
      expect(repo.fuelLogs, isEmpty);
      expect(repo.scheduledRides, isEmpty);

      repo.addDocument(
        BikeDocument(
          id: 'doc-1',
          kind: DocumentKind.rc,
          referenceNumber: 'KA01AB1234',
          expiresAt: DateTime(2030, 1, 1),
        ),
      );
      repo.addReminder(
        const ServiceReminder(id: 'rem-1', title: 'Oil Change', dueKm: 10000),
      );
      repo.addFuelLog(
        FuelLogEntry(
          id: 'fuel-1',
          date: DateTime(2026, 12, 1),
          odometerKm: 5000,
          liters: 10,
          costInr: 1050,
        ),
      );
      repo.saveScheduledRide(
        ScheduledRide(
          id: 'trip-1',
          title: 'Nandi Dawn Run',
          startTime: DateTime(2027, 1, 10, 5, 30),
          meetPoint: 'Hebbal Flyover',
          rsvpCount: 3,
          isGoing: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final reloaded = EncryptedGarageRepository(store: store);
      await reloaded.load();
      expect(reloaded.documents.length, 1);
      expect(reloaded.documents.first.referenceNumber, 'KA01AB1234');
      expect(reloaded.reminders.length, 1);
      expect(reloaded.fuelLogs.length, 1);
      expect(reloaded.scheduledRides.length, 1);
      expect(reloaded.scheduledRides.first.title, 'Nandi Dawn Run');
      expect(reloaded.scheduledRides.first.isGoing, isTrue);

      reloaded.deleteDocument('doc-1');
      reloaded.deleteReminder('rem-1');
      reloaded.deleteFuelLog('fuel-1');
      reloaded.deleteScheduledRide('trip-1');
      await Future<void>.delayed(Duration.zero);

      final afterDelete = EncryptedGarageRepository(store: store);
      await afterDelete.load();
      expect(afterDelete.documents, isEmpty);
      expect(afterDelete.reminders, isEmpty);
      expect(afterDelete.fuelLogs, isEmpty);
      expect(afterDelete.scheduledRides, isEmpty);
    });
  });

  group('Phase 4: VehicleArtwork offline vector widget', () {
    testWidgets('renders vehicle and pillion silhouettes without network images', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                VehicleArtwork(vehicleLabel: 'Royal Enfield Himalayan 450'),
                VehicleArtwork(vehicleLabel: '', isPillion: true, compact: true),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(Image), findsNothing);
      expect(find.text('Royal Enfield Himalayan 450'), findsOneWidget);
      expect(find.byIcon(Icons.two_wheeler_rounded), findsWidgets);
      expect(find.byIcon(Icons.airline_seat_recline_normal_rounded), findsOneWidget);
    });
  });

  group('Phase 5: Maps, Voice Queue, Scheduled Rides & Security Contracts', () {
    test('VoiceAnnouncerService records queued utterances in FIFO order', () async {
      final voice = VoiceAnnouncerService(enableTtsEngine: false);
      await voice.announceAllGood('Aarav');
      await voice.announceFuelStop(
        riderName: 'Meera',
        placeName: 'HP Petrol Pump',
        distanceLabel: '2.1 km',
      );
      expect(voice.spokenHistory.length, 2);
      expect(voice.spokenHistory[0], contains('Aarav says: All good'));
      expect(voice.spokenHistory[1], contains('Meera needs fuel'));
    });

    test('ApiScheduledRidesRepository.buildInviteLink uses /join/{id}', () {
      final repo = ApiScheduledRidesRepository(
        apiBaseUrl: 'https://alongside-api-6n6b.onrender.com',
        getAccessToken: () => 'tok',
      );
      addTearDown(repo.dispose);
      expect(
        repo.buildInviteLink(
          appDomain: 'alongside-api-6n6b.onrender.com',
          rideId: 'ABC123',
        ),
        'https://alongside-api-6n6b.onrender.com/join/ABC123',
      );
    });

    test('R2OfflineMapService rejects non-200 HTTP response', () async {
      final mockClient = MockClient(
        (_) async => http.Response('Not Found', 404),
      );
      final svc = R2OfflineMapService(
        baseR2Url: 'https://maps.example.com',
        client: mockClient,
      );
      const region = OfflineMapRegion(
        id: 'test_region',
        name: 'Test',
        subtitle: 'Test region',
        sizeMb: 1.0,
        pmtilesUrl: 'https://maps.example.com/test.pmtiles',
      );
      expect(
        () => svc.downloadRegion(region).toList(),
        throwsA(isA<Exception>()),
      );
    });

    test('TurnCredentialClient parses FastAPI /v1/rtc/turn-credentials response', () async {
      final mockClient = MockClient((req) async {
        expect(req.url.path, '/v1/rtc/turn-credentials');
        expect(req.headers['Authorization'], 'Bearer jwt-123');
        return http.Response(
          jsonEncode({
            'uris': ['turn:turn.alongside.app:3478?transport=udp'],
            'username': '1700000000:u1',
            'credential': 'hmac-secret',
            'ttl': 3600,
          }),
          200,
        );
      });
      final client = TurnCredentialClient(
        tokenWorkerBaseUrl: 'https://alongside-api-6n6b.onrender.com',
        getAccessToken: () => 'jwt-123',
        client: mockClient,
      );
      final creds = await client.fetchCredentials(identity: 'u1');
      expect(creds, isNotNull);
      expect(creds!.username, '1700000000:u1');
      expect(creds.urls.first, contains('turn.alongside.app'));
    });

    test('ApiRideRepository invokes onUnauthorized on HTTP 401', () async {
      var unauthorizedCalled = false;
      final mockClient = MockClient((_) async => http.Response('Unauthorized', 401));
      final repo = ApiRideRepository(
        apiBaseUrl: 'https://alongside-api-6n6b.onrender.com',
        getAccessToken: () => 'expired-token',
        getUserId: () => 'u1',
        onUnauthorized: () => unauthorizedCalled = true,
        client: mockClient,
      );
      addTearDown(repo.dispose);
      await repo.fetchMyRooms();
      expect(unauthorizedCalled, isTrue);
    });
  });
}
