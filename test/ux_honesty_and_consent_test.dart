import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/bluetooth_audio_service.dart';
import 'package:alongside/data/services/network_resilience_service.dart';
import 'package:alongside/data/services/weather_service.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/emergency_card.dart';
import 'package:alongside/services/auth_service.dart';
import 'package:alongside/ui/core/alongside_logo.dart';
import 'package:alongside/ui/features/auth/auth_screen.dart';
import 'package:alongside/ui/features/intercom/view_models/intercom_view_model.dart';
import 'package:alongside/ui/features/intercom/views/intercom_view.dart';
import 'package:alongside/ui/features/onboarding/onboarding_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('EmergencyCard medical safety defaults', () {
    test('default and fromMap({}) never invent O+ blood group or None allergies', () {
      const card = EmergencyCard();
      expect(card.bloodGroup, isEmpty);
      expect(card.allergies, isEmpty);
      expect(card.toSosSummary(), isNot(contains('Blood:')));
      expect(card.toSosSummary(), isNot(contains('Allergies:')));

      final parsed = EmergencyCard.fromMap(const {});
      expect(parsed.bloodGroup, isEmpty);
      expect(parsed.allergies, isEmpty);
      expect(parsed.toSosSummary(), isNot(contains('Blood:')));
      expect(parsed.toSosSummary(), isNot(contains('Allergies:')));
    });

    test('explicit blood group and allergies are included in SOS summary', () {
      const card = EmergencyCard(
        fullName: 'Alex',
        bloodGroup: 'B+',
        allergies: 'Penicillin',
      );
      expect(card.toSosSummary(), contains('Blood: B+'));
      expect(card.toSosSummary(), contains('Allergies: Penicillin'));
    });
  });

  testWidgets('AuthScreen Terms checkbox defaults to unchecked', (tester) async {
    final auth = AppRiderAuthService(
      apiBaseUrl: '',
      secureStore: InMemorySecureKvStore(),
    );
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(
          authService: auth,
          initialSignUp: true,
          onAuthenticated: () {},
        ),
      ),
    );

    final checkbox = tester.widget<CheckboxListTile>(find.byType(CheckboxListTile));
    expect(checkbox.value, isFalse);
  });

  testWidgets('OnboardingView allows continuing without granting permissions',
      (tester) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingView(
          onComplete: () => completed = true,
        ),
      ),
    );

    await tester.tap(find.text('Skip to Permissions'));
    await tester.pumpAndSettle();

    expect(find.text('Continue without permissions'), findsOneWidget);
    await tester.tap(find.text('Continue without permissions'));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('IntercomView without a room shows Standby and JOIN A ROOM',
      (tester) async {
    final network = NetworkResilienceService();
    final vm = IntercomViewModel(
      rideRepository: LocalRideRepository(),
      bluetoothService: BluetoothAudioService(),
      webrtcService: WebRtcIntercomService(),
      networkService: network,
    );

    try {
      await tester.pumpWidget(
        MaterialApp(
          home: IntercomView(viewModel: vm),
        ),
      );
      await tester.pump();

      expect(find.text('Standby · No room'), findsOneWidget);
      expect(find.text('JOIN A ROOM'), findsOneWidget);
      expect(find.text('HOLD TO TALK'), findsNothing);
      expect(find.textContaining('32k'), findsNothing);
    } finally {
      vm.dispose();
      network.dispose();
    }
  });

  test('RideWeatherSummary.unavailable never invents temp or sunset', () {
    final w = RideWeatherSummary.unavailable();
    expect(w.isUnavailable, isTrue);
    expect(w.toBannerText(), equals('Weather unavailable'));
    expect(w.toBannerText(), isNot(contains('°C')));
    expect(w.toBannerText(), isNot(contains('Sunset')));
  });

  test('OpenMeteoWeatherService caches per location (two-location test)', () async {
    final client = MockClient((req) async {
      final lat = req.url.queryParameters['latitude'];
      if (lat == '12.97') {
        return http.Response(
          '{"current":{"temperature_2m":26,"precipitation":0},"daily":{"sunset":["2026-12-22T18:01"]}}',
          200,
        );
      }
      return http.Response(
        '{"current":{"temperature_2m":14,"precipitation":0},"daily":{"sunset":["2026-12-22T17:20"]}}',
        200,
      );
    });

    final service = OpenMeteoWeatherService(client: client);
    final blr = await service.fetchRouteWeather(lat: 12.97, lng: 77.59);
    final del = await service.fetchRouteWeather(lat: 28.61, lng: 77.20);

    expect(blr.tempCelsius, equals(26));
    expect(del.tempCelsius, equals(14));
    expect(blr.sunsetTime, equals('18:01'));
    expect(del.sunsetTime, equals('17:20'));
  });

  test('OpenMeteoWeatherService reports current rain accurately and DemoWeatherService labels Sample', () async {
    final rainClient = MockClient((_) async => http.Response(
          '{"current":{"temperature_2m":22,"precipitation":1.5},"daily":{"sunset":["2026-12-22T18:00"]}}',
          200,
        ));
    final rain = await OpenMeteoWeatherService(client: rainClient)
        .fetchRouteWeather(lat: 12.97, lng: 77.59);
    expect(rain.rainWarning, equals('Rain at this location'));
    expect(rain.rainWarning, isNot(contains('ahead')));

    final missingPrecipClient = MockClient((_) async => http.Response(
          '{"current":{"temperature_2m":22},"daily":{"sunset":["2026-12-22T18:00"]}}',
          200,
        ));
    final unknownPrecip =
        await OpenMeteoWeatherService(client: missingPrecipClient)
            .fetchRouteWeather(lat: 13.00, lng: 77.60);
    expect(unknownPrecip.rainWarning, equals('Precipitation unknown'));

    final sample = await DemoWeatherService()
        .fetchRouteWeather(lat: 12.97, lng: 77.59);
    expect(sample.isSample, isTrue);
    expect(sample.toBannerText(), startsWith('Sample ·'));
    expect(
      sample.copyWith(isStale: true).toBannerText(),
      contains('Cached · may be outdated'),
    );
  });

  testWidgets('AlongsideHeaderLogo renders in light and dark themes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        home: const Scaffold(body: AlongsideHeaderLogo()),
      ),
    );
    expect(find.text('Alongside'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(body: AlongsideHeaderLogo()),
      ),
    );
    expect(find.text('Alongside'), findsOneWidget);
  });
}
