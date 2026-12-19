import 'package:flutter_test/flutter_test.dart';
import 'package:ridelink/data/services/garage_repository.dart';
import 'package:ridelink/data/services/offline_queue_store.dart';

void main() {
  group('DemoGarageRepository', () {
    test('tracks expiring documents, reminders, and scheduled ride RSVPs', () {
      final garage = DemoGarageRepository();
      expect(garage.documents.length, 3);
      expect(garage.documents.any((d) => d.isExpiringSoon()), isTrue);
      expect(garage.badges, isNotEmpty);

      final firstRide = garage.scheduledRides.first;
      final initialGoing = firstRide.isGoing;
      final initialCount = firstRide.rsvpCount;
      garage.toggleRsvp(firstRide.id);
      expect(garage.scheduledRides.first.isGoing, !initialGoing);
      expect(
        garage.scheduledRides.first.rsvpCount,
        initialCount + (initialGoing ? -1 : 1),
      );

      garage.toggleReminder(garage.reminders.first.id);
      expect(garage.reminders.first.completed, isTrue);
    });
  });

  group('OfflineQueueStore', () {
    test('enqueues, lists, and clears offline actions', () async {
      final store = InMemoryOfflineQueueStore();
      await store.enqueue(
        QueuedOfflineAction(
          id: 'q1',
          type: 'expense',
          payload: const {'amount': 500},
          createdAt: DateTime(2026, 12, 19),
        ),
      );
      expect((await store.listPending()).length, 1);
      await store.clearAll();
      expect(await store.listPending(), isEmpty);
    });
  });
}
