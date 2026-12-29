import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/ride_group.dart';
import '../../domain/models/ride_pin.dart';
import '../../domain/models/rider.dart';

abstract class RideRepository {
  bool get isServerBacked;
  String get currentUserId;
  RideGroup? get currentGroup;

  Stream<RideGroup?> watchCurrentGroup();
  Stream<List<Rider>> watchMembers(String rideId);
  Stream<List<RidePin>> watchPins(String rideId);
  Stream<List<Expense>> watchExpenses(String rideId);

  Future<RideGroup> createRideGroup({
    required String groupName,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  });

  Future<RideGroup?> joinRideByCode({
    required String code,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  });

  Future<void> updateSelfState({
    required String rideId,
    double? lat,
    double? lng,
    double? speedKmh,
    double? heading,
    bool? isSpeaking,
    bool? isMuted,
    String? intercomBrand,
    RiderRole? role,
  });

  Future<void> addMemberManually({
    required String rideId,
    required String name,
    required String bikeName,
    required String intercomBrand,
    RiderRole role = RiderRole.member,
  });

  Future<void> addPin(String rideId, RidePin pin);
  Future<void> addExpense(String rideId, Expense expense);
  Future<void> settleDebt({
    required String rideId,
    required String fromUid,
    required String toUid,
    required double amount,
    required String fromName,
    required String toName,
  });
}

/// Clean local repository with NO fake demo riders/data.
/// Used when the API server is not configured or while offline: starts empty until
/// the rider creates or joins a room.
class LocalRideRepository implements RideRepository {
  final _uuid = const Uuid();
  final _groupController = StreamController<RideGroup?>.broadcast();
  final _membersController = StreamController<List<Rider>>.broadcast();
  final _pinsController = StreamController<List<RidePin>>.broadcast();
  final _expensesController = StreamController<List<Expense>>.broadcast();

  RideGroup? _group;
  final List<Rider> _members = [];
  final List<RidePin> _pins = [];
  final List<Expense> _expenses = [];

  @override
  bool get isServerBacked => false;

  @override
  String get currentUserId => 'rider_self';

  @override
  RideGroup? get currentGroup => _group;

  String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random.secure();
    return List.generate(6, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  @override
  Stream<RideGroup?> watchCurrentGroup() async* {
    yield _group;
    yield* _groupController.stream;
  }

  @override
  Stream<List<Rider>> watchMembers(String rideId) async* {
    yield List.unmodifiable(_members);
    yield* _membersController.stream;
  }

  @override
  Stream<List<RidePin>> watchPins(String rideId) async* {
    yield List.unmodifiable(_pins);
    yield* _pinsController.stream;
  }

  @override
  Stream<List<Expense>> watchExpenses(String rideId) async* {
    yield List.unmodifiable(_expenses);
    yield* _expensesController.stream;
  }

  @override
  Future<RideGroup> createRideGroup({
    required String groupName,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  }) async {
    final code = _generateCode();
    _group = RideGroup(
      id: _uuid.v4(),
      name: groupName,
      code: code,
      createdBy: currentUserId,
      memberIds: [currentUserId],
      createdAt: DateTime.now(),
    );
    _members
      ..clear()
      ..add(
        Rider(
          uid: currentUserId,
          displayName: riderName.isEmpty ? 'You' : riderName,
          bikeName: bikeName.isEmpty ? 'Motorcycle' : bikeName,
          intercomBrand: intercomBrand,
          lat: 12.9716,
          lng: 77.5946,
          speedKmh: 0,
          isCurrentUser: true,
          role: RiderRole.lead,
          updatedAt: DateTime.now(),
        ),
      );
    _pins.clear();
    _expenses.clear();

    _groupController.add(_group);
    _membersController.add(List.unmodifiable(_members));
    _pinsController.add(List.unmodifiable(_pins));
    _expensesController.add(List.unmodifiable(_expenses));
    return _group!;
  }

  @override
  Future<RideGroup?> joinRideByCode({
    required String code,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  }) async {
    final cleanCode = _extractCode(code);
    if (cleanCode.isEmpty) return null;

    _group = RideGroup(
      id: 'room_$cleanCode',
      name: 'Ride Room $cleanCode',
      code: cleanCode,
      createdBy: currentUserId,
      memberIds: [currentUserId],
      createdAt: DateTime.now(),
    );
    _members
      ..clear()
      ..add(
        Rider(
          uid: currentUserId,
          displayName: riderName.isEmpty ? 'You' : riderName,
          bikeName: bikeName.isEmpty ? 'Motorcycle' : bikeName,
          intercomBrand: intercomBrand,
          lat: 12.9716,
          lng: 77.5946,
          speedKmh: 0,
          isCurrentUser: true,
          role: RiderRole.member,
          updatedAt: DateTime.now(),
        ),
      );
    _pins.clear();
    _expenses.clear();

    _groupController.add(_group);
    _membersController.add(List.unmodifiable(_members));
    _pinsController.add(List.unmodifiable(_pins));
    _expensesController.add(List.unmodifiable(_expenses));
    return _group;
  }

  String _extractCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('://') || trimmed.contains('/join')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        final q = uri.queryParameters['code'];
        if (q != null && q.trim().isNotEmpty) return q.trim().toUpperCase();
        if (uri.pathSegments.isNotEmpty) {
          final last = uri.pathSegments.last.trim().toUpperCase();
          if (last.isNotEmpty && last != 'JOIN') return last;
        }
      }
    }
    return trimmed.toUpperCase();
  }

  @override
  Future<void> updateSelfState({
    required String rideId,
    double? lat,
    double? lng,
    double? speedKmh,
    double? heading,
    bool? isSpeaking,
    bool? isMuted,
    String? intercomBrand,
    RiderRole? role,
  }) async {
    final idx = _members.indexWhere((m) => m.uid == currentUserId);
    if (idx == -1) return;
    _members[idx] = _members[idx].copyWith(
      lat: lat,
      lng: lng,
      speedKmh: speedKmh,
      heading: heading,
      isSpeaking: isSpeaking,
      isMuted: isMuted,
      intercomBrand: intercomBrand,
      role: role,
      updatedAt: DateTime.now(),
    );
    _membersController.add(List.unmodifiable(_members));
  }

  @override
  Future<void> addMemberManually({
    required String rideId,
    required String name,
    required String bikeName,
    required String intercomBrand,
    RiderRole role = RiderRole.member,
  }) async {
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    _members.add(
      Rider(
        uid: _uuid.v4(),
        displayName: name,
        bikeName: bikeName.isEmpty ? 'Motorcycle' : bikeName,
        intercomBrand:
            intercomBrand.isEmpty ? 'Bluetooth Headset' : intercomBrand,
        lat: (self?.lat ?? 12.9716) + 0.001,
        lng: (self?.lng ?? 77.5946) + 0.001,
        role: role,
        updatedAt: DateTime.now(),
      ),
    );
    _membersController.add(List.unmodifiable(_members));
  }

  @override
  Future<void> addPin(String rideId, RidePin pin) async {
    _pins.insert(0, pin);
    _pinsController.add(List.unmodifiable(_pins));
  }

  @override
  Future<void> addExpense(String rideId, Expense expense) async {
    _expenses.insert(0, expense);
    _expensesController.add(List.unmodifiable(_expenses));
    await _persistExpenses(rideId);
  }

  static const _localExpensesKeyPrefix = 'alongside_local_expenses_v1_';

  Future<void> _persistExpenses(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_expenses.map((e) => e.toMap()).toList());
      await prefs.setString('$_localExpensesKeyPrefix$rideId', payload);
    } catch (_) {}
  }

  Future<void> loadExpenses(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_localExpensesKeyPrefix$rideId');
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List;
      _expenses
        ..clear()
        ..addAll(list.map((e) => Expense.fromMap(Map<String, dynamic>.from(e as Map))));
      _expensesController.add(List.unmodifiable(_expenses));
    } catch (_) {}
  }

  @override
  Future<void> settleDebt({
    required String rideId,
    required String fromUid,
    required String toUid,
    required double amount,
    required String fromName,
    required String toName,
  }) async {
    await addExpense(
      rideId,
      Expense(
        id: _uuid.v4(),
        title: '$fromName settled with $toName',
        category: ExpenseCategory.settlement,
        amount: amount,
        paidBy: fromUid,
        splitAmong: [toUid],
        isSettlement: true,
        createdBy: currentUserId,
        createdAt: DateTime.now(),
      ),
    );
  }
}

/// Offline / Local Demo repository kept for automated tests.
class LocalDemoRideRepository implements RideRepository {
  LocalDemoRideRepository() {
    _seedDemoRide();
  }

  final _uuid = const Uuid();
  final _groupController = StreamController<RideGroup?>.broadcast();
  final _membersController = StreamController<List<Rider>>.broadcast();
  final _pinsController = StreamController<List<RidePin>>.broadcast();
  final _expensesController = StreamController<List<Expense>>.broadcast();

  RideGroup? _group;
  final List<Rider> _members = [];
  final List<RidePin> _pins = [];
  final List<Expense> _expenses = [];

  @override
  bool get isServerBacked => false;

  @override
  String get currentUserId => 'rider_you';

  @override
  RideGroup? get currentGroup => _group;

  void _seedDemoRide() {
    _group = RideGroup(
      id: 'demo_ride_nandi',
      name: 'Nandi Hills Sunday Run',
      code: 'NANDI6',
      createdBy: 'rider_you',
      memberIds: const ['rider_you', 'rider_arjun', 'rider_maya', 'rider_kabir'],
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    );

    _members.addAll([
      Rider(
        uid: 'rider_you',
        displayName: 'You',
        bikeName: 'Triumph Tiger 900',
        intercomBrand: 'Cardo Packtalk Edge',
        lat: 13.1986,
        lng: 77.7066,
        speedKmh: 68,
        heading: 15,
        isSpeaking: false,
        isMuted: true,
        isConnected: true,
        isCurrentUser: true,
        batteryPercent: 86,
        role: RiderRole.lead,
        updatedAt: DateTime.now(),
      ),
      Rider(
        uid: 'rider_arjun',
        displayName: 'Arjun',
        bikeName: 'RE Himalayan 450',
        intercomBrand: 'Sena 50S',
        lat: 13.2042,
        lng: 77.7098,
        speedKmh: 71,
        heading: 18,
        isSpeaking: true,
        isMuted: false,
        isConnected: true,
        batteryPercent: 72,
        updatedAt: DateTime.now(),
      ),
      Rider(
        uid: 'rider_maya',
        displayName: 'Maya',
        bikeName: 'KTM 390 Adventure',
        intercomBrand: 'BluArmor C30',
        lat: 13.1930,
        lng: 77.7031,
        speedKmh: 64,
        heading: 12,
        isSpeaking: false,
        isMuted: false,
        isConnected: true,
        batteryPercent: 91,
        updatedAt: DateTime.now(),
      ),
      Rider(
        uid: 'rider_kabir',
        displayName: 'Kabir',
        bikeName: 'BMW F850GS',
        intercomBrand: 'FreedConn FX',
        lat: 13.1885,
        lng: 77.6995,
        speedKmh: 62,
        heading: 14,
        isSpeaking: false,
        isMuted: true,
        isConnected: true,
        batteryPercent: 64,
        role: RiderRole.sweep,
        updatedAt: DateTime.now(),
      ),
    ]);

    _pins.addAll([
      RidePin(
        id: 'pin_1',
        type: RidePinType.fuel,
        label: 'Shell Highway Pitstop',
        lat: 13.2120,
        lng: 77.7145,
        createdBy: 'rider_arjun',
        createdByName: 'Arjun',
        createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
      ),
      RidePin(
        id: 'pin_2',
        type: RidePinType.rest,
        label: 'Chai & Breakfast Point',
        lat: 13.2250,
        lng: 77.7210,
        createdBy: 'rider_maya',
        createdByName: 'Maya',
        createdAt: DateTime.now().subtract(const Duration(minutes: 8)),
      ),
    ]);

    _expenses.addAll([
      Expense(
        id: 'exp_1',
        title: 'Morning Breakfast & Chai',
        category: ExpenseCategory.food,
        amount: 1280,
        paidBy: 'rider_you',
        splitAmong: const ['rider_you', 'rider_arjun', 'rider_maya', 'rider_kabir'],
        createdBy: 'rider_you',
        createdAt: DateTime.now().subtract(const Duration(hours: 1, minutes: 10)),
      ),
      Expense(
        id: 'exp_2',
        title: 'Highway Toll & Entry',
        category: ExpenseCategory.tolls,
        amount: 400,
        paidBy: 'rider_arjun',
        splitAmong: const ['rider_you', 'rider_arjun', 'rider_maya', 'rider_kabir'],
        createdBy: 'rider_arjun',
        createdAt: DateTime.now().subtract(const Duration(minutes: 42)),
      ),
      Expense(
        id: 'exp_3',
        title: 'Group Fuel Top-up (2 Bikes)',
        category: ExpenseCategory.fuel,
        amount: 1500,
        paidBy: 'rider_maya',
        splitAmong: const ['rider_maya', 'rider_kabir'],
        createdBy: 'rider_maya',
        createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
      ),
    ]);
  }

  @override
  Stream<RideGroup?> watchCurrentGroup() async* {
    yield _group;
    yield* _groupController.stream;
  }

  @override
  Stream<List<Rider>> watchMembers(String rideId) async* {
    yield List.unmodifiable(_members);
    yield* _membersController.stream;
  }

  @override
  Stream<List<RidePin>> watchPins(String rideId) async* {
    yield List.unmodifiable(_pins);
    yield* _pinsController.stream;
  }

  @override
  Stream<List<Expense>> watchExpenses(String rideId) async* {
    yield List.unmodifiable(_expenses);
    yield* _expensesController.stream;
  }

  @override
  Future<RideGroup> createRideGroup({
    required String groupName,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  }) async {
    final code = _uuid.v4().substring(0, 6).toUpperCase();
    _group = RideGroup(
      id: _uuid.v4(),
      name: groupName,
      code: code,
      createdBy: currentUserId,
      memberIds: _members.map((m) => m.uid).toList(),
      createdAt: DateTime.now(),
    );
    final idx = _members.indexWhere((m) => m.uid == currentUserId);
    if (idx != -1) {
      _members[idx] = _members[idx].copyWith(
        displayName: riderName,
        bikeName: bikeName,
        intercomBrand: intercomBrand,
      );
    }
    _groupController.add(_group);
    _membersController.add(List.unmodifiable(_members));
    return _group!;
  }

  @override
  Future<RideGroup?> joinRideByCode({
    required String code,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  }) async {
    _group = RideGroup(
      id: 'joined_${code.toUpperCase()}',
      name: 'Ride Group ${code.toUpperCase()}',
      code: code.toUpperCase(),
      createdBy: 'rider_arjun',
      memberIds: _members.map((m) => m.uid).toList(),
      createdAt: DateTime.now(),
    );
    _groupController.add(_group);
    _membersController.add(List.unmodifiable(_members));
    return _group;
  }

  @override
  Future<void> updateSelfState({
    required String rideId,
    double? lat,
    double? lng,
    double? speedKmh,
    double? heading,
    bool? isSpeaking,
    bool? isMuted,
    String? intercomBrand,
    RiderRole? role,
  }) async {
    final idx = _members.indexWhere((m) => m.uid == currentUserId);
    if (idx == -1) return;
    _members[idx] = _members[idx].copyWith(
      lat: lat,
      lng: lng,
      speedKmh: speedKmh,
      heading: heading,
      isSpeaking: isSpeaking,
      isMuted: isMuted,
      intercomBrand: intercomBrand,
      role: role,
      updatedAt: DateTime.now(),
    );
    _membersController.add(List.unmodifiable(_members));
  }

  @override
  Future<void> addMemberManually({
    required String rideId,
    required String name,
    required String bikeName,
    required String intercomBrand,
    RiderRole role = RiderRole.member,
  }) async {
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    _members.add(
      Rider(
        uid: _uuid.v4(),
        displayName: name,
        bikeName: bikeName.isEmpty ? 'Motorcycle' : bikeName,
        intercomBrand:
            intercomBrand.isEmpty ? 'Bluetooth Headset' : intercomBrand,
        lat: (self?.lat ?? 12.9716) + 0.001,
        lng: (self?.lng ?? 77.5946) + 0.001,
        role: role,
        updatedAt: DateTime.now(),
      ),
    );
    _membersController.add(List.unmodifiable(_members));
  }

  @override
  Future<void> addPin(String rideId, RidePin pin) async {
    _pins.insert(0, pin);
    _pinsController.add(List.unmodifiable(_pins));
  }

  @override
  Future<void> addExpense(String rideId, Expense expense) async {
    _expenses.insert(0, expense);
    _expensesController.add(List.unmodifiable(_expenses));
    await _persistExpenses(rideId);
  }

  static const _localExpensesKeyPrefix = 'alongside_local_expenses_v1_';

  Future<void> _persistExpenses(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_expenses.map((e) => e.toMap()).toList());
      await prefs.setString('$_localExpensesKeyPrefix$rideId', payload);
    } catch (_) {}
  }

  Future<void> loadExpenses(String rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_localExpensesKeyPrefix$rideId');
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List;
      _expenses
        ..clear()
        ..addAll(list.map((e) => Expense.fromMap(Map<String, dynamic>.from(e as Map))));
      _expensesController.add(List.unmodifiable(_expenses));
    } catch (_) {}
  }

  @override
  Future<void> settleDebt({
    required String rideId,
    required String fromUid,
    required String toUid,
    required double amount,
    required String fromName,
    required String toName,
  }) async {
    await addExpense(
      rideId,
      Expense(
        id: _uuid.v4(),
        title: '$fromName settled with $toName',
        category: ExpenseCategory.settlement,
        amount: amount,
        paidBy: fromUid,
        splitAmong: [toUid],
        isSettlement: true,
        createdBy: currentUserId,
        createdAt: DateTime.now(),
      ),
    );
  }
}
