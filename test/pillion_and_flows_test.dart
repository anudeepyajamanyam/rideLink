import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/bluetooth_audio_service.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/data/services/network_resilience_service.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/rider_profile.dart';
import 'package:alongside/services/audio_router_service.dart';
import 'package:alongside/ui/features/home/home_view.dart';
import 'package:alongside/ui/features/intercom/view_models/intercom_view_model.dart';
import 'package:alongside/ui/features/intercom/views/add_members_sheet.dart';
import 'package:alongside/ui/features/onboarding/rider_setup_screen.dart';

void main() {
  test('RiderType supports pillion rider profile cleanly', () {
    const profile = RiderProfile(
      name: 'Priya',
      riderType: RiderType.pillion,
    );
    expect(profile.riderType.isPillion, isTrue);
    expect(profile.fullBikeName, 'Pillion / Passenger');

    final map = profile.toMap();
    final roundTrip = RiderProfile.fromMap(map);
    expect(roundTrip.riderType, RiderType.pillion);
    expect(roundTrip.riderType.label, 'Pillion / Passenger');
  });

  testWidgets('RiderSetupScreen lets user select Pillion passenger mode',
      (tester) async {
    RiderProfile? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderSetupScreen(
          initialProfile: const RiderProfile(name: 'Priya'),
          emergencyCardRepository: InMemoryEmergencyCardRepository(),
          onComplete: (p) => saved = p,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pillion'), findsOneWidget);
    await tester.tap(find.text('Pillion'));
    await tester.pump();

    expect(find.text('Passenger Details (Optional)'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(saved?.riderType, RiderType.pillion);
  });

  testWidgets('HomeView shows honest empty state in prod (no fake Coorg ride)',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeView(
          riderProfile: const RiderProfile(name: 'Anudeep'),
          audioRouter: AudioRouterService(),
          networkService: NetworkResilienceService(),
          emergencyCardRepository: InMemoryEmergencyCardRepository(),
          useDemo: false,
          onStartRide: () {},
          onOpenIntercom: () {},
          onOpenMap: () {},
          onOpenExpenses: () {},
          onOpenProfile: () {},
          onOpenSafety: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Coorg Misty Dawn Run'), findsNothing);
    final emptyState = find.text('No upcoming trips scheduled');
    await tester.scrollUntilVisible(
      emptyState,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(emptyState, findsOneWidget);
  });

  testWidgets('AddMembersSheet validates empty traveler name and supports pillion',
      (tester) async {
    final repo = LocalRideRepository();
    await repo.createRideGroup(
      groupName: 'Weekend Crew',
      riderName: 'Anudeep',
      bikeName: 'Himalayan 450',
      intercomBrand: 'Cardo',
    );
    final network = NetworkResilienceService();
    final vm = IntercomViewModel(
      rideRepository: repo,
      bluetoothService: BluetoothAudioService(),
      webrtcService: WebRtcIntercomService(),
      networkService: network,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AddMembersSheet(viewModel: vm)),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Quick Add Rider'));
    await tester.pump();

    await tester.tap(find.text('Add Traveler to Channel'));
    await tester.pump();
    expect(find.text('Please enter a traveler name.'), findsOneWidget);

    // Submit a valid pillion passenger (leave vehicle blank to default to Pillion / Passenger)
    await tester.enterText(
      find.widgetWithText(TextField, 'Rider / Pillion Name *'),
      'Priya',
    );
    await tester.tap(find.text('Add Traveler to Channel'));
    await tester.pumpAndSettle();

    final added = vm.members.where((m) => m.displayName == 'Priya').toList();
    expect(added.length, 1);
    expect(added.first.bikeName, 'Pillion / Passenger');

    vm.dispose();
    network.dispose();
  });
}
