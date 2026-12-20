import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/services/garage_repository.dart';
import 'package:alongside/domain/models/garage_item.dart';

void main() {
  group('Phase 6 encrypted garage & expiry checker', () {
    test('EncryptedGarageRepository starts empty and persists across reload',
        () async {
      final store = InMemorySecureKvStore();
      final repo = EncryptedGarageRepository(store: store);
      expect(repo.documents, isEmpty);
      expect(repo.reminders, isEmpty);
      expect(repo.fuelLogs, isEmpty);

      repo.addDocument(
        BikeDocument(
          id: 'dl_1',
          kind: DocumentKind.license,
          referenceNumber: 'KA01-2020-001122',
          expiresAt: DateTime.now().add(const Duration(days: 15)),
        ),
      );
      repo.addReminder(
        const ServiceReminder(id: 'srv_1', title: 'Oil change', dueKm: 10000),
      );
      repo.addFuelLog(
        FuelLogEntry(
          id: 'f1',
          date: DateTime(2026, 5, 1),
          odometerKm: 9000,
          liters: 10,
          costInr: 1020,
        ),
      );
      repo.addFuelLog(
        FuelLogEntry(
          id: 'f2',
          date: DateTime(2026, 5, 8),
          odometerKm: 9350,
          liters: 10,
          costInr: 1020,
        ),
      );

      final reloaded = EncryptedGarageRepository(store: store);
      await reloaded.load();
      expect(reloaded.documents.length, 1);
      expect(reloaded.reminders.length, 1);
      expect(reloaded.fuelLogs.length, 2);

      final expiring = GarageExpiryChecker.expiringDocuments(reloaded.documents);
      expect(expiring.length, 1);

      final due = GarageExpiryChecker.dueServices(
        reloaded.reminders,
        currentOdometerKm: 9600,
      );
      expect(due.length, 1);

      expect(
        GarageExpiryChecker.computeAverageMileageKmPerL(reloaded.fuelLogs),
        closeTo(35.0, 0.01),
      );
    });
  });
}
