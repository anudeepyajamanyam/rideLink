import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/ui/features/rides/create_ride_sheet.dart';
import 'package:alongside/ui/features/safety/safety_centre_sheet.dart';

void main() {
  testWidgets('CreateRideSheet validates empty name and submits valid ride', (
    tester,
  ) async {
    String? createdName;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CreateRideSheet(
            onCreateRide: (res) async {
              createdName = res.groupName;
            },
          ),
        ),
      ),
    );

    final submitBtn = find.text('Create Trip & Get Code');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Please enter a trip or group name.'), findsOneWidget);
    expect(createdName, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Trip / Group Name *'),
      'Coorg Coffee Run',
    );
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();
    expect(createdName, 'Coorg Coffee Run');
  });

  testWidgets('SafetyCentreSheet does NOT trigger SOS on single tap', (
    tester,
  ) async {
    var sosTriggered = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SafetyCentreSheet(
            emergencyCardRepository: InMemoryEmergencyCardRepository(),
            members: const [],
            currentLat: 12.97,
            currentLng: 77.59,
            onTriggerSos: () => sosTriggered = true,
            onSilentLeave: () {},
            onDeleteAllData: () async {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('HOLD 2s FOR SOS ALERT'));
    await tester.pump();
    expect(sosTriggered, isFalse);
  });
}
