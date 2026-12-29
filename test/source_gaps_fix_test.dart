import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/domain/models/rider_profile.dart';
import 'package:alongside/services/audio_router_service.dart';
import 'package:alongside/services/auth_service.dart';
import 'package:alongside/ui/features/auth/auth_screen.dart';
import 'package:alongside/ui/features/profile/profile_view.dart';
import 'package:alongside/ui/features/safety/safety_centre_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Real source gap fixes (no real emails or SOS sent)', () {
    test('AppRiderAuthService validates email and reports honest error offline',
        () async {
      final auth = AppRiderAuthService(
        apiBaseUrl: '',
        secureStore: InMemorySecureKvStore(),
      );

      expect(await auth.sendPasswordResetEmail(''), isFalse);
      expect(auth.lastError, contains('valid email'));

      expect(await auth.sendPasswordResetEmail('not-an-email'), isFalse);
      expect(auth.lastError, contains('valid email'));

      expect(await auth.sendPasswordResetEmail('rider@example.com'), isFalse);
      expect(auth.lastError, contains('not configured on the API server'));
      auth.dispose();
    });

    test('UnavailableTripShareService fails honestly instead of faking a link',
        () async {
      final service = UnavailableTripShareService();
      expect(service.activeSession, isNull);
      expect(
        () => service.startTripShare(
          riderName: 'Anudeep',
          lat: 12.97,
          lng: 77.59,
          batteryPercent: 80,
        ),
        throwsStateError,
      );
    });

    testWidgets('AuthScreen Forgot password shows honest API error offline',
        (tester) async {
      final auth = AppRiderAuthService(
        apiBaseUrl: '',
        secureStore: InMemorySecureKvStore(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScreen(
            authService: auth,
            onAuthenticated: () {},
          ),
        ),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Email Address'),
        'rider@example.com',
      );
      final forgotBtn = find.text('Forgot password?');
      await tester.ensureVisible(forgotBtn);
      await tester.tap(forgotBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('not configured on the API server'),
        findsWidgets,
      );
      auth.dispose();
    });

    testWidgets('ProfileView in prod does not show demo Coorg ride or docs',
        (tester) async {
      final auth = AppRiderAuthService(
        apiBaseUrl: '',
        secureStore: InMemorySecureKvStore(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileView(
              authService: auth,
              riderProfile: const RiderProfile(name: 'Anudeep'),
              onProfileUpdated: (_) {},
              audioRouter: AudioRouterService(),
              emergencyCardRepository: InMemoryEmergencyCardRepository(),
              useDemo: false,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Coorg Misty Dawn Run'), findsNothing);
      expect(find.text('POL-884210'), findsNothing);
      auth.dispose();
    });

    testWidgets(
        'SafetyCentreSheet in prod honestly labels Trip-Share as requiring backend URL',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafetyCentreSheet(
              emergencyCardRepository: InMemoryEmergencyCardRepository(),
              members: const [],
              currentLat: 12.97,
              currentLng: 77.59,
              onTriggerSos: () {},
              onSilentLeave: () {},
              onDeleteAllData: () async {},
              useDemo: false,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('Trip-Share requires backend URL'),
        findsOneWidget,
      );
    });
  });
}
