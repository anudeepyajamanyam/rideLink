import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/bike_catalog_service.dart';
import 'package:alongside/data/services/bluetooth_audio_service.dart';
import 'package:alongside/data/services/network_resilience_service.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/intercom_catalog.dart';
import 'package:alongside/domain/models/rider_profile.dart';
import 'package:alongside/ui/features/intercom/view_models/intercom_view_model.dart';
import 'package:alongside/ui/features/intercom/views/bluetooth_wizard_sheet.dart';
import 'package:alongside/ui/features/onboarding/rider_profile_sheet.dart';

void main() {
  group('IntercomCatalog & RiderProfile', () {
    test('lists major intercom brands with pairing steps', () {
      expect(IntercomCatalog.supported.length, greaterThanOrEqualTo(6));
      final brands = IntercomCatalog.supported.map((s) => s.brand).toList();
      expect(brands, containsAll(['Cardo', 'Sena', 'BluArmor', 'FreedConn']));
      expect(
        IntercomCatalog.supported.every((s) => s.pairingSteps.isNotEmpty),
        isTrue,
      );
    });

    test('RiderProfile round-trips JSON with rider type and bike', () {
      const profile = RiderProfile(
        name: 'Anudeep',
        riderType: RiderType.packLead,
        bikeMake: 'Royal Enfield',
        bikeModel: 'Himalayan 450',
        bikeImageUrl: 'https://example.com/himalayan.jpg',
      );
      final decoded = RiderProfile.fromMap(profile.toMap());
      expect(decoded.name, 'Anudeep');
      expect(decoded.riderType, RiderType.packLead);
      expect(decoded.fullBikeName, 'Royal Enfield Himalayan 450');
    });
  });

  testWidgets('BluetoothWizardSheet shows Supported Models tab', (tester) async {
    final network = NetworkResilienceService();
    final vm = IntercomViewModel(
      rideRepository: LocalRideRepository(),
      bluetoothService: BluetoothAudioService(),
      webrtcService: WebRtcIntercomService(),
      networkService: network,
    );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: BluetoothWizardSheet(viewModel: vm))),
    );
    await tester.pump();

    await tester.tap(find.text('Supported Models'));
    await tester.pumpAndSettle();

    expect(find.text('Cardo'), findsOneWidget);
    expect(find.text('Sena'), findsOneWidget);
    expect(find.text('BluArmor'), findsOneWidget);

    vm.dispose();
    network.dispose();
  });

  testWidgets('RiderProfileSheet renders rider types and bike dropdowns',
      (tester) async {
    RiderProfile? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RiderProfileSheet(
            initialProfile: const RiderProfile(),
            bikeCatalogService: DemoBikeCatalogService(),
            onSaved: (p) => saved = p,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Rider & Bike Profile'), findsOneWidget);
    expect(find.text('Pack Lead'), findsOneWidget);
    await tester.tap(find.text('Pack Lead'));
    await tester.ensureVisible(find.text('Save Rider Profile'));
    await tester.tap(find.text('Save Rider Profile'));
    await tester.pump();

    expect(saved?.riderType, RiderType.packLead);
  });
}
