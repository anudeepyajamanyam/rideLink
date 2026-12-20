import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/ui/features/intercom/views/ride_mode_overlay.dart';
import 'package:alongside/ui/features/onboarding/onboarding_view.dart';
import 'package:alongside/ui/features/tracking/views/ride_summary_sheet.dart';

void main() {
  testWidgets('OnboardingView walks through 3 screens and completes',
      (tester) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingView(
          onComplete: () => completed = true,
          requestPermissionsOverride: () async => true,
        ),
      ),
    );

    expect(find.text('Any intercom, one channel'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Safety that respects your privacy'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Plain-language permissions'), findsOneWidget);
    await tester.tap(find.text('Start Riding'));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('RideModeOverlay displays speed and huge PTT orb', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RideModeOverlay(
          speedKmh: 74,
          isPttPressed: false,
          onPttDown: () => pressed = true,
          onPttUp: () {},
          onExitRideMode: () {},
        ),
      ),
    );

    expect(find.text('74'), findsOneWidget);
    expect(find.text('HOLD TO TALK'), findsOneWidget);
    await tester.tap(find.text('HOLD TO TALK'));
    expect(pressed, isTrue);
  });

  testWidgets('RideSummarySheet renders stats', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RideSummarySheet(
            rideName: 'Nandi Hills Sunday Run',
            distanceKm: 62.4,
            durationMinutes: 95,
            topSpeedKmh: 94,
            riderCount: 4,
          ),
        ),
      ),
    );

    expect(find.text('62.4 km'), findsOneWidget);
    expect(find.text('95m'), findsOneWidget);
    expect(find.text('94 km/h'), findsOneWidget);
  });
}
