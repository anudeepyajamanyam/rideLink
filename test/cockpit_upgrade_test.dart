import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/data/services/location_service.dart';
import 'package:alongside/data/services/network_resilience_service.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/rider_profile.dart';
import 'package:alongside/services/audio_router_service.dart';
import 'package:alongside/services/auth_service.dart';
import 'package:alongside/services/overpass_pitstop_service.dart';
import 'package:alongside/services/room_sync_service.dart';
import 'package:alongside/services/voice_announcer_service.dart';
import 'package:alongside/ui/cockpit/rider_cockpit_screen.dart';
import 'package:alongside/ui/features/profile/profile_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OverpassPitstopService', () {
    test('parses and sorts nearest fuel stops by distance', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'elements': [
              {
                'id': 2,
                'lat': 12.9900,
                'lon': 77.6100,
                'tags': {'name': 'Shell Highway'},
              },
              {
                'id': 1,
                'lat': 12.9750,
                'lon': 77.5960,
                'tags': {'name': 'IndianOil'},
              },
            ],
          }),
          200,
        );
      });
      final service = OverpassPitstopService(client: mockClient);
      final stops = await service.fetchNearestFuelStops(
        lat: 12.9716,
        lon: 77.5946,
      );
      expect(stops.length, 2);
      expect(stops.first.name, 'IndianOil');
      expect(stops.last.name, 'Shell Highway');
      expect(stops.first.distanceMeters < stops.last.distanceMeters, isTrue);
    });
  });

  group('AudioRouterService & RiderCockpitScreen', () {
    test('persists headset gear and toggles speakerphone fallback', () async {
      SharedPreferences.setMockInitialValues({});
      final router = AudioRouterService();
      await router.loadPreferences();
      expect(router.savedHeadset, isNull);

      await router.saveHeadset(
        const SavedHeadsetGear(name: 'Cardo Packtalk', brand: 'Cardo'),
      );
      expect(router.savedHeadset?.name, 'Cardo Packtalk');
      expect(router.audioMode, CockpitAudioMode.bluetoothHeadset);

      await router.toggleAudioMode();
      expect(router.audioMode, CockpitAudioMode.phoneSpeaker);
    });

    testWidgets('cockpit hides BT clutter until added and speaks All Good', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final audioRouter = AudioRouterService();
      final voiceAnnouncer = VoiceAnnouncerService(enableTtsEngine: false);
      final networkService = NetworkResilienceService();
      final webrtcService = WebRtcIntercomService();
      final repo = LocalRideRepository();
      final roomSync = RoomSyncService(
        rideRepository: repo,
        webrtcService: webrtcService,
        networkService: networkService,
        locationService: LocationService(),
        audioRouter: audioRouter,
        voiceAnnouncer: voiceAnnouncer,
        enableUdpMesh: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RiderCockpitScreen(
            roomSync: roomSync,
            overpassService: OverpassPitstopService(),
            forceFallbackMap: true,
            skipInitialGps: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Connect Intercom'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(find.byIcon(Icons.my_location), findsOneWidget);
      expect(find.text('Alerts'), findsOneWidget);
      await tester.tap(find.text('Alerts'));
      await tester.pumpAndSettle();

      expect(find.text('All Good'), findsOneWidget);
      expect(find.text('Fuel Stop'), findsOneWidget);
      expect(find.text('Pit Stop'), findsOneWidget);

      await tester.tap(find.text('All Good'));
      await tester.pumpAndSettle();
      expect(voiceAnnouncer.spokenHistory.last, contains('All good'));

      await tester.runAsync(() async {
        await audioRouter.saveHeadset(
          const SavedHeadsetGear(name: 'Sena 50S', brand: 'Sena'),
        );
      });
      await tester.pump();
      expect(find.text('Sena 50S • Saved'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      roomSync.dispose();
      networkService.dispose();
    });

    testWidgets('ProfileView supports email sign-in, rider info, and sign-out', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final authService = AppRiderAuthService(secureStore: InMemorySecureKvStore());
      await authService.initialize();
      final audioRouter = AudioRouterService();
      final emergencyRepo = InMemoryEmergencyCardRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileView(
            authService: authService,
            riderProfile: const RiderProfile(
              name: 'Anudeep',
              bikeMake: 'Royal Enfield',
              bikeModel: 'Himalayan 450',
            ),
            onProfileUpdated: (_) {},
            audioRouter: audioRouter,
            emergencyCardRepository: emergencyRepo,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Sign In to Rider Account'), findsOneWidget);
      expect(find.text('Royal Enfield Himalayan 450'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Email Address'),
        'rider@alongside.app',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password (6+ chars)'),
        'secret123',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('rider@alongside.app'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
    });
  });
}
