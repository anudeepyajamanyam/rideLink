import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../core/security/secure_kv_store.dart';
import '../../domain/models/garage_item.dart';

class FuelLogEntry {
  const FuelLogEntry({
    required this.id,
    required this.date,
    required this.odometerKm,
    required this.liters,
    required this.costInr,
  });

  final String id;
  final DateTime date;
  final double odometerKm;
  final double liters;
  final double costInr;

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'odometerKm': odometerKm,
        'liters': liters,
        'costInr': costInr,
      };

  factory FuelLogEntry.fromMap(Map<String, dynamic> map) => FuelLogEntry(
        id: map['id'] as String? ?? '',
        date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
        odometerKm: (map['odometerKm'] as num?)?.toDouble() ?? 0,
        liters: (map['liters'] as num?)?.toDouble() ?? 0,
        costInr: (map['costInr'] as num?)?.toDouble() ?? 0,
      );
}

class GarageExpiryChecker {
  const GarageExpiryChecker._();

  static List<BikeDocument> expiringDocuments(
    List<BikeDocument> docs, {
    DateTime? now,
  }) =>
      docs.where((d) => d.isExpiringSoon(now)).toList();

  static List<ServiceReminder> dueServices(
    List<ServiceReminder> reminders, {
    required int currentOdometerKm,
  }) =>
      reminders
          .where((r) => !r.completed && currentOdometerKm >= r.dueKm - 500)
          .toList();

  /// Computes average mileage (km/L) across ordered fuel logs.
  static double computeAverageMileageKmPerL(List<FuelLogEntry> logs) {
    if (logs.length < 2) return 0;
    final sorted = List<FuelLogEntry>.from(logs)
      ..sort((a, b) => a.odometerKm.compareTo(b.odometerKm));
    final distance = sorted.last.odometerKm - sorted.first.odometerKm;
    final liters = sorted.skip(1).fold<double>(0, (s, e) => s + e.liters);
    if (distance <= 0 || liters <= 0) return 0;
    return distance / liters;
  }
}

abstract class GarageRepository extends ChangeNotifier {
  List<BikeDocument> get documents;
  List<ServiceReminder> get reminders;
  List<ScheduledRide> get scheduledRides;
  List<String> get badges;

  void addDocument(BikeDocument doc);
  void toggleReminder(String id);
  void toggleRsvp(String rideId);
  void saveScheduledRide(ScheduledRide ride);
  void deleteScheduledRide(String rideId);
}

/// Production encrypted garage repository stored on-device via Android Keystore
/// AES-256-GCM (`SecureKvStore`). Starts empty — zero hardcoded mock records.
class EncryptedGarageRepository extends GarageRepository {
  EncryptedGarageRepository({SecureKvStore? store})
      : _store = store ?? AndroidSecureKvStore();

  static const _storageKey = 'alongside_garage_vault_enc_v1';
  final SecureKvStore _store;

  final List<BikeDocument> _documents = [];
  final List<ServiceReminder> _reminders = [];
  final List<ScheduledRide> _scheduledRides = [];
  final List<FuelLogEntry> _fuelLogs = [];

  @override
  List<BikeDocument> get documents => List.unmodifiable(_documents);

  @override
  List<ServiceReminder> get reminders => List.unmodifiable(_reminders);

  @override
  List<ScheduledRide> get scheduledRides => List.unmodifiable(_scheduledRides);

  List<FuelLogEntry> get fuelLogs => List.unmodifiable(_fuelLogs);

  @override
  List<String> get badges => const [];

  Future<void> load() async {
    final raw = await _store.read(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _documents
        ..clear()
        ..addAll(
          (map['documents'] as List? ?? const [])
              .map((e) => BikeDocument.fromMap(Map<String, dynamic>.from(e as Map))),
        );
      _reminders
        ..clear()
        ..addAll(
          (map['reminders'] as List? ?? const []).map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return ServiceReminder(
              id: m['id'] as String? ?? '',
              title: m['title'] as String? ?? '',
              dueKm: (m['dueKm'] as num?)?.toInt() ?? 0,
              completed: m['completed'] as bool? ?? false,
            );
          }),
        );
      _fuelLogs
        ..clear()
        ..addAll(
          (map['fuelLogs'] as List? ?? const [])
              .map((e) => FuelLogEntry.fromMap(Map<String, dynamic>.from(e as Map))),
        );
      _scheduledRides
        ..clear()
        ..addAll(
          (map['scheduledRides'] as List? ?? const [])
              .map((e) => ScheduledRide.fromMap(Map<String, dynamic>.from(e as Map))),
        );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persist() async {
    final payload = jsonEncode({
      'documents': _documents.map((d) => d.toMap()).toList(),
      'reminders': _reminders
          .map((r) => {
                'id': r.id,
                'title': r.title,
                'dueKm': r.dueKm,
                'completed': r.completed,
              })
          .toList(),
      'fuelLogs': _fuelLogs.map((f) => f.toMap()).toList(),
      'scheduledRides': _scheduledRides.map((r) => r.toMap()).toList(),
    });
    await _store.write(_storageKey, payload);
  }

  void deleteDocument(String id) {
    _documents.removeWhere((d) => d.id == id);
    notifyListeners();
    _persist();
  }

  void deleteReminder(String id) {
    _reminders.removeWhere((r) => r.id == id);
    notifyListeners();
    _persist();
  }

  void deleteFuelLog(String id) {
    _fuelLogs.removeWhere((f) => f.id == id);
    notifyListeners();
    _persist();
  }

  @override
  void addDocument(BikeDocument doc) {
    _documents.add(doc);
    notifyListeners();
    _persist();
  }

  void addReminder(ServiceReminder reminder) {
    _reminders.add(reminder);
    notifyListeners();
    _persist();
  }

  void addFuelLog(FuelLogEntry entry) {
    _fuelLogs.add(entry);
    notifyListeners();
    _persist();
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
    _persist();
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
    _persist();
  }

  @override
  void saveScheduledRide(ScheduledRide ride) {
    final idx = _scheduledRides.indexWhere((r) => r.id == ride.id);
    if (idx >= 0) {
      _scheduledRides[idx] = ride;
    } else {
      _scheduledRides.insert(0, ride);
    }
    notifyListeners();
    _persist();
  }

  @override
  void deleteScheduledRide(String rideId) {
    _scheduledRides.removeWhere((r) => r.id == rideId);
    notifyListeners();
    _persist();
  }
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
      isGoing: false,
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

  @override
  void saveScheduledRide(ScheduledRide ride) {
    final idx = _scheduledRides.indexWhere((r) => r.id == ride.id);
    if (idx >= 0) {
      _scheduledRides[idx] = ride;
    } else {
      _scheduledRides.insert(0, ride);
    }
    notifyListeners();
  }

  @override
  void deleteScheduledRide(String rideId) {
    _scheduledRides.removeWhere((r) => r.id == rideId);
    notifyListeners();
  }
}
