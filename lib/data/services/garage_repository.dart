import 'package:flutter/foundation.dart';
import '../../domain/models/garage_item.dart';

abstract class GarageRepository extends ChangeNotifier {
  List<BikeDocument> get documents;
  List<ServiceReminder> get reminders;
  List<ScheduledRide> get scheduledRides;
  List<String> get badges;

  void addDocument(BikeDocument doc);
  void toggleReminder(String id);
  void toggleRsvp(String rideId);
}

class DemoGarageRepository extends GarageRepository {
  final List<BikeDocument> _documents = [
    BikeDocument(
      id: 'doc_rc',
      kind: DocumentKind.rc,
      referenceNumber: 'KA-01-XX-9001',
      expiresAt: DateTime.now().add(const Duration(days: 900)),
    ),
    BikeDocument(
      id: 'doc_ins',
      kind: DocumentKind.insurance,
      referenceNumber: 'POL-884210',
      expiresAt: DateTime.now().add(const Duration(days: 14)), // expiring soon
    ),
    BikeDocument(
      id: 'doc_puc',
      kind: DocumentKind.puc,
      referenceNumber: 'PUC-33912',
      expiresAt: DateTime.now().add(const Duration(days: 95)),
    ),
  ];

  final List<ServiceReminder> _reminders = [
    const ServiceReminder(
      id: 'srv_1',
      title: 'Chain clean & lube',
      dueKm: 12500,
    ),
    const ServiceReminder(
      id: 'srv_2',
      title: 'Engine oil & filter',
      dueKm: 15000,
    ),
  ];

  final List<ScheduledRide> _scheduledRides = [
    ScheduledRide(
      id: 'sched_1',
      title: 'Coorg Misty Dawn Run',
      startTime: DateTime.now().add(const Duration(days: 6)),
      meetPoint: 'NICE Road Cloverleaf, 5:30 AM',
      rsvpCount: 7,
      isGoing: true,
    ),
  ];

  @override
  List<BikeDocument> get documents => List.unmodifiable(_documents);

  @override
  List<ServiceReminder> get reminders => List.unmodifiable(_reminders);

  @override
  List<ScheduledRide> get scheduledRides => List.unmodifiable(_scheduledRides);

  @override
  List<String> get badges => const ['Dawn Patrol', 'Sweep Guardian', '500 km Club'];

  @override
  void addDocument(BikeDocument doc) {
    _documents.add(doc);
    notifyListeners();
  }

  @override
  void toggleReminder(String id) {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final cur = _reminders[idx];
    _reminders[idx] = ServiceReminder(
      id: cur.id,
      title: cur.title,
      dueKm: cur.dueKm,
      completed: !cur.completed,
    );
    notifyListeners();
  }

  @override
  void toggleRsvp(String rideId) {
    final idx = _scheduledRides.indexWhere((r) => r.id == rideId);
    if (idx == -1) return;
    final cur = _scheduledRides[idx];
    final nextGoing = !cur.isGoing;
    _scheduledRides[idx] = cur.copyWith(
      isGoing: nextGoing,
      rsvpCount: cur.rsvpCount + (nextGoing ? 1 : -1),
    );
    notifyListeners();
  }
}
