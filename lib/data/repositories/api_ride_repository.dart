import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/ride_group.dart';
import '../../domain/models/ride_pin.dart';
import '../../domain/models/rider.dart';
import 'ride_repository.dart';

/// Ride repository backed by the open-source Alongside FastAPI + PostgreSQL API.
/// Keeps a local stream cache so UI updates stay instantaneous while syncing with Postgres.
class ApiRideRepository implements RideRepository {
  ApiRideRepository({
    required this.apiBaseUrl,
    required this.getAccessToken,
    required this.getUserId,
    this.onUnauthorized,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiBaseUrl;
  final String? Function() getAccessToken;
  final String Function() getUserId;
  final VoidCallback? onUnauthorized;
  final http.Client _client;
  final _uuid = const Uuid();

  final _groupController = StreamController<RideGroup?>.broadcast();
  final _membersController = StreamController<List<Rider>>.broadcast();
  final _pinsController = StreamController<List<RidePin>>.broadcast();
  final _expensesController = StreamController<List<Expense>>.broadcast();

  RideGroup? _currentGroup;
  final List<Rider> _members = [];
  final List<RidePin> _pins = [];
  final List<Expense> _expenses = [];

  Map<String, String> _headers() {
    final token = getAccessToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  @override
  bool get isServerBacked => true;

  @override
  String get currentUserId => getUserId();

  @override
  RideGroup? get currentGroup => _currentGroup;

  @override
  Stream<RideGroup?> watchCurrentGroup() => _groupController.stream;

  @override
  Stream<List<Rider>> watchMembers(String rideId) => _membersController.stream;

  @override
  Stream<List<RidePin>> watchPins(String rideId) {
    _refreshPins(rideId);
    return _pinsController.stream;
  }

  Future<void> _refreshPins(String rideId) async {
    try {
      final resp = await _client
          .get(
            Uri.parse('$apiBaseUrl/v1/trips/$rideId/pins'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
        return;
      }
      if (resp.statusCode != 200) return;
      final rows = jsonDecode(resp.body) as List;
      _pins
        ..clear()
        ..addAll(rows.map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          final typeName = m['pin_type']?.toString() ?? 'stop';
          final type = RidePinType.values.firstWhere(
            (t) => t.name == typeName,
            orElse: () => RidePinType.regroup,
          );
          return RidePin(
            id: m['id']?.toString() ?? _uuid.v4(),
            type: type,
            label: m['label']?.toString() ?? type.label,
            lat: (m['lat'] as num?)?.toDouble() ?? 0,
            lng: (m['lng'] as num?)?.toDouble() ?? 0,
            createdBy: m['user_id']?.toString() ?? currentUserId,
            createdByName: m['user_name']?.toString() ?? 'Member',
            createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
                DateTime.now(),
          );
        }));
      _pinsController.add(List.unmodifiable(_pins));
    } catch (_) {}
  }

  @override
  Stream<List<Expense>> watchExpenses(String rideId) {
    _refreshExpenses(rideId);
    return _expensesController.stream;
  }

  Future<void> _refreshExpenses(String rideId) async {
    try {
      final resp = await _client
          .get(
            Uri.parse('$apiBaseUrl/v1/trips/$rideId/expenses'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
        return;
      }
      if (resp.statusCode != 200) return;
      final rows = jsonDecode(resp.body) as List;
      _expenses
        ..clear()
        ..addAll(rows.map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          final catName = m['category']?.toString() ?? 'fuel';
          final cat = ExpenseCategory.values.firstWhere(
            (c) => c.name == catName,
            orElse: () => ExpenseCategory.fuel,
          );
          final rawSplit = m['split_among'];
          final splitAmong = rawSplit is List && rawSplit.isNotEmpty
              ? rawSplit.map((u) => u.toString()).toList()
              : (_members.isNotEmpty
                  ? _members.map((r) => r.uid).toList()
                  : [currentUserId]);
          final rawPaise = m['amount_paise'] as num?;
          final amount = rawPaise != null
              ? rawPaise.toInt() / 100.0
              : (m['amount'] as num?)?.toDouble() ?? 0.0;
          final rawCustom = m['custom_shares_paise'];
          final customShares = <String, double>{
            if (rawCustom is Map)
              for (final entry in rawCustom.entries)
                entry.key.toString(): (entry.value as num).toInt() / 100.0,
          };
          return Expense(
            id: m['id']?.toString() ?? _uuid.v4(),
            title: m['title']?.toString() ?? 'Expense',
            category: cat,
            amount: amount,
            paidBy: m['paid_by_user_id']?.toString() ?? currentUserId,
            splitAmong: splitAmong,
            customShares: customShares,
            isSettlement: m['is_settlement'] == true ||
                cat == ExpenseCategory.settlement,
            createdBy: m['paid_by_user_id']?.toString() ?? currentUserId,
            createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
                DateTime.now(),
          );
        }));
      _expensesController.add(List.unmodifiable(_expenses));
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> fetchMyRooms() async {
    final token = getAccessToken();
    if (token == null || token.isEmpty) return const [];
    try {
      final resp = await _client.get(
        Uri.parse('$apiBaseUrl/v1/trips'),
        headers: _headers(),
      );
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
        return const [];
      }
      if (resp.statusCode != 200) return const [];
      final rows = jsonDecode(resp.body) as List;
      return rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Rider>> fetchRoomMembers(String rideId) async {
    final token = getAccessToken();
    if (token == null || token.isEmpty) return const [];
    try {
      final resp = await _client.get(
        Uri.parse('$apiBaseUrl/v1/trips/$rideId/members'),
        headers: _headers(),
      );
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
        return const [];
      }
      if (resp.statusCode != 200) return const [];
      final rows = jsonDecode(resp.body) as List;
      return rows.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final uid = m['user_id']?.toString() ?? '';
        final roleStr = m['role']?.toString() ?? 'member';
        final role = switch (roleStr) {
          'leader' => RiderRole.lead,
          'sweep' => RiderRole.sweep,
          _ => RiderRole.member,
        };
        return Rider(
          uid: uid,
          displayName: m['display_name']?.toString() ?? 'Rider',
          bikeName: m['vehicle_name']?.toString() ?? '',
          intercomBrand: 'Phone / Earbuds',
          lat: 0,
          lng: 0,
          role: role,
          isCurrentUser: uid == currentUserId,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> leaveRoom(String rideId) async {
    try {
      final resp = await _client.post(
        Uri.parse('$apiBaseUrl/v1/trips/$rideId/leave'),
        headers: _headers(),
      );
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
        return false;
      }
      if (_currentGroup?.id == rideId) {
        resetLocalState();
      }
      return resp.statusCode == 204 || resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  void resetLocalState() {
    _currentGroup = null;
    _members.clear();
    _pins.clear();
    _expenses.clear();
    _groupController.add(null);
    _membersController.add(const []);
    _pinsController.add(const []);
    _expensesController.add(const []);
  }

  void dispose() {
    _groupController.close();
    _membersController.close();
    _pinsController.close();
    _expensesController.close();
    _client.close();
  }

  @override
  Future<RideGroup> createRideGroup({
    required String groupName,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  }) async {
    final resp = await _client.post(
      Uri.parse('$apiBaseUrl/v1/trips'),
      headers: _headers(),
      body: jsonEncode({'title': groupName.trim()}),
    );
    if (resp.statusCode != 201 && resp.statusCode != 200) {
      throw Exception('Failed to create trip (HTTP ${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final ownerId = data['owner_id']?.toString() ?? currentUserId;
    final group = RideGroup(
      id: data['id']?.toString() ?? _uuid.v4(),
      code: data['room_code']?.toString() ?? '000000',
      name: data['title']?.toString() ?? groupName.trim(),
      createdBy: ownerId,
      memberIds: [ownerId],
      createdAt: DateTime.tryParse(data['start_time']?.toString() ?? '') ??
          DateTime.now(),
      isActive: true,
    );
    _currentGroup = group;
    _members
      ..clear()
      ..add(
        Rider(
          uid: currentUserId,
          displayName: riderName,
          bikeName: bikeName,
          intercomBrand: intercomBrand,
          lat: 0,
          lng: 0,
          isCurrentUser: true,
          role: RiderRole.lead,
        ),
      );
    _groupController.add(group);
    _membersController.add(List.unmodifiable(_members));
    return group;
  }

  @override
  Future<RideGroup?> joinRideByCode({
    required String code,
    required String riderName,
    required String bikeName,
    required String intercomBrand,
  }) async {
    final resp = await _client.post(
      Uri.parse('$apiBaseUrl/v1/trips/join'),
      headers: _headers(),
      body: jsonEncode({'room_code': code.trim().toUpperCase()}),
    );
    if (resp.statusCode == 404) return null;
    if (resp.statusCode == 401) {
      throw Exception('Please sign in again to join a room.');
    }
    if (resp.statusCode == 422) {
      throw Exception('Room code must be 6 characters.');
    }
    if (resp.statusCode != 200) {
      throw Exception('Could not join room (HTTP ${resp.statusCode}).');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final ownerId = data['owner_id']?.toString() ?? '';
    final group = RideGroup(
      id: data['id']?.toString() ?? _uuid.v4(),
      code: data['room_code']?.toString() ?? code.trim().toUpperCase(),
      name: data['title']?.toString() ?? 'Group Trip',
      createdBy: ownerId,
      memberIds: {if (ownerId.isNotEmpty) ownerId, currentUserId}.toList(),
      createdAt: DateTime.tryParse(data['start_time']?.toString() ?? '') ??
          DateTime.now(),
      isActive: true,
    );
    _currentGroup = group;
    _members
      ..clear()
      ..add(
        Rider(
          uid: currentUserId,
          displayName: riderName,
          bikeName: bikeName,
          intercomBrand: intercomBrand,
          lat: 0,
          lng: 0,
          isCurrentUser: true,
        ),
      );
    _groupController.add(group);
    _membersController.add(List.unmodifiable(_members));
    final serverMembers = await fetchRoomMembers(group.id);
    if (serverMembers.isNotEmpty) {
      _members
        ..clear()
        ..addAll(serverMembers);
      _membersController.add(List.unmodifiable(_members));
    }
    await _refreshExpenses(group.id);
    return group;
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
    if (idx != -1) {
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
  }

  @override
  Future<void> addMemberManually({
    required String rideId,
    required String name,
    required String bikeName,
    required String intercomBrand,
    RiderRole role = RiderRole.member,
  }) async {
    _members.add(
      Rider(
        uid: 'manual_${_uuid.v4().substring(0, 8)}',
        displayName: name,
        bikeName: bikeName,
        intercomBrand: intercomBrand,
        lat: 0,
        lng: 0,
        role: role,
      ),
    );
    _membersController.add(List.unmodifiable(_members));
  }

  @override
  Future<void> addPin(String rideId, RidePin pin) async {
    _pins.insert(0, pin);
    _pinsController.add(List.unmodifiable(_pins));
    try {
      final resp = await _client
          .post(
            Uri.parse('$apiBaseUrl/v1/trips/$rideId/pins'),
            headers: _headers(),
            body: jsonEncode({
              'pin_type': pin.type.name,
              'label': pin.label,
              'lat': pin.lat,
              'lng': pin.lng,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
      }
    } catch (_) {}
  }

  @override
  Future<void> addExpense(String rideId, Expense expense) async {
    _expenses.insert(0, expense);
    _expensesController.add(List.unmodifiable(_expenses));
    try {
      final resp = await _client
          .post(
            Uri.parse('$apiBaseUrl/v1/trips/$rideId/expenses'),
            headers: _headers(),
            body: jsonEncode({
              'title': expense.title,
              'category': expense.category.name,
              'amount_paise': expense.amountPaise,
              'paid_by_user_id': expense.paidBy,
              'split_among': expense.splitAmong.toSet().toList(),
              'custom_shares_paise': {
                for (final e in expense.customShares.entries)
                  e.key: (e.value * 100).round(),
              },
              'is_settlement': expense.isSettlement,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 401) {
        onUnauthorized?.call();
      }
      if (resp.statusCode == 201 || resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final serverId = data['id']?.toString();
        if (serverId != null && serverId.isNotEmpty) {
          final idx = _expenses.indexWhere((e) => e.id == expense.id);
          if (idx != -1) {
            _expenses[idx] = Expense(
              id: serverId,
              title: expense.title,
              category: expense.category,
              amount: expense.amount,
              paidBy: expense.paidBy,
              splitAmong: expense.splitAmong,
              isSettlement: expense.isSettlement,
              createdBy: expense.createdBy,
              createdAt: expense.createdAt,
            );
            _expensesController.add(List.unmodifiable(_expenses));
          }
        }
        return;
      }
      _expenses.removeWhere((e) => e.id == expense.id);
      _expensesController.add(List.unmodifiable(_expenses));
      throw Exception('Failed to save expense (HTTP ${resp.statusCode}).');
    } catch (e) {
      _expenses.removeWhere((e) => e.id == expense.id);
      _expensesController.add(List.unmodifiable(_expenses));
      rethrow;
    }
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
        title: '$fromName paid $toName',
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
