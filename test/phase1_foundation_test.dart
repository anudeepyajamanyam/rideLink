import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/services/auth_service.dart';
import 'package:alongside/ui/core/theme.dart';
import 'package:alongside/ui/features/auth/auth_screen.dart';
import 'package:alongside/ui/features/onboarding/welcome_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AlongsideTheme uses exact Stitch design system color tokens', () {
    expect(AlongsideTheme.brandOrange, const Color(0xFFF95E13));
    expect(AlongsideTheme.midnight, const Color(0xFF111214));
    expect(AlongsideTheme.successGreen, const Color(0xFF22C55E));
    expect(AlongsideTheme.warningAmber, const Color(0xFFF59E0B));
    expect(AlongsideTheme.emergencyRed, const Color(0xFFEF4444));
    expect(AlongsideTheme.warmIvory, const Color(0xFFF7F7F8));
  });

  testWidgets('WelcomeScreen triggers Get Started and Sign In', (tester) async {
    var started = false;
    var signedIn = false;
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeScreen(
          onGetStarted: () => started = true,
          onSignIn: () => signedIn = true,
        ),
      ),
    );

    expect(find.text('Alongside'), findsOneWidget);
    expect(find.text('One trip. One voice. One connected crew.'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    expect(started, isTrue);
    await tester.tap(find.text('Sign In'));
    expect(signedIn, isTrue);
  });

  testWidgets('AuthScreen validates password mismatch on Sign Up', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AppRiderAuthService(secureStore: InMemorySecureKvStore());
    await auth.initialize();

    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(
          authService: auth,
          initialSignUp: true,
          onAuthenticated: () {},
        ),
      ),
    );

    await tester.enterText(find.widgetWithText(TextField, 'Rider Name'), 'Anudeep');
    await tester.enterText(
      find.widgetWithText(TextField, 'Email Address'),
      'anudeep@alongside.app',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password (6+ characters)'),
      'secret123',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirm Password'),
      'different123',
    );

    final termsBox = find.byType(CheckboxListTile);
    await tester.ensureVisible(termsBox);
    await tester.tap(termsBox);
    await tester.pump();

    final createBtn = find.widgetWithText(FilledButton, 'Create Account');
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pump();
    expect(find.text('Passwords do not match.'), findsOneWidget);
  });
}
