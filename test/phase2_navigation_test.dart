import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/data/services/location_service.dart';
import 'package:alongside/data/services/offline_map_service.dart';
import 'package:alongside/data/services/poi_service.dart';
import 'package:alongside/data/services/quota_logger.dart';
import 'package:alongside/data/services/routing_service.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/data/services/weather_service.dart';
import 'package:alongside/domain/models/ride_route.dart';
import 'package:alongside/ui/features/tracking/view_models/tracking_view_model.dart';
import 'package:alongside/ui/features/tracking/views/tracking_view.dart';

void main() {
  group('RideRoute GPX & Regroup Detection', () {
    test('exports and re-imports GPX route with hairpin regroup points', () {
      const route = RideRoute(
        id: 'r1',
        name: 'Nandi Hairpins',
        points: [
          LatLng(13.2000, 77.7000),
          LatLng(13.2200, 77.7000), // straight north
          LatLng(13.2200, 77.7200), // sharp 90 deg east turn
          LatLng(13.2400, 77.7200),
        ],
      );

      final gpxXml = route.toGpxString();
      expect(gpxXml, contains('Nandi Hairpins'));

      final parsed = RideRoute.fromGpxString(gpxXml);
      expect(parsed.points.length, 4);
      expect(parsed.totalDistanceKm, greaterThan(4.0));
      expect(parsed.regroupPoints, isNotEmpty);
    });
  });

  group('OfflineMapService & QuotaLogger', () {
    test('downloads and deletes offline region', () async {
      final service = DemoOfflineMapService();
      final initial = await service.listRegions();
      expect(initial.length, 3);
      expect(initial.firstWhere((r) => r.id == 'coorg').isDownloaded, isFalse);

      final coorg = initial.firstWhere((r) => r.id == 'coorg');
      final progressValues = await service.downloadRegion(coorg).toList();
      expect(progressValues.last, 1.0);

      final afterDownload = await service.listRegions();
      expect(
        afterDownload.firstWhere((r) => r.id == 'coorg').isDownloaded,
        isTrue,
      );

      await service.deleteRegion('coorg');
      final afterDelete = await service.listRegions();
      expect(
        afterDelete.firstWhere((r) => r.id == 'coorg').isDownloaded,
        isFalse,
      );
    });

    test('QuotaLogger tracks calls', () {
      QuotaLogger.instance.reset();
      QuotaLogger.instance.recordCall('openMeteo');
      QuotaLogger.instance.recordCall('openMeteo');
      expect(QuotaLogger.instance.countFor('openMeteo'), 2);
      expect(QuotaLogger.instance.isNearLimit('openMeteo'), isFalse);
    });
  });

  testWidgets('TrackingView shows OSM attribution, weather, and offline maps',
      (tester) async {
    final repo = LocalDemoRideRepository();
    final vm = TrackingViewModel(
      rideRepository: repo,
      locationService: LocationService(),
      sosService: DemoSosService(),
      emergencyCardRepository: InMemoryEmergencyCardRepository(),
      routingService: DemoRoutingService(),
      offlineMapService: DemoOfflineMapService(),
      poiService: DemoPoiService(),
      weatherService: DemoWeatherService(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: TrackingView(viewModel: vm, useTestMapPlaceholder: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.textContaining('Sunset 18:12'), findsOneWidget);

    await tester.tap(find.text('Offline maps'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Offline Riding Regions'), findsOneWidget);
    expect(find.text('Coorg (Kodagu)'), findsOneWidget);

    vm.dispose();
  });
}
