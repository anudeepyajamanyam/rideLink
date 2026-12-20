import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class QueuedOfflineAction {
  const QueuedOfflineAction({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
  });

  final String id;
  final String type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'payload': payload,
        'createdAt': createdAt.toIso8601String(),
      };

  factory QueuedOfflineAction.fromMap(Map<String, dynamic> map) {
    return QueuedOfflineAction(
      id: map['id'] as String? ?? '',
      type: map['type'] as String? ?? 'ping',
      payload: Map<String, dynamic>.from(map['payload'] as Map? ?? const {}),
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Persistent local store for offline queued actions & cached rides.
abstract class OfflineQueueStore {
  Future<List<QueuedOfflineAction>> listPending();
  Future<void> enqueue(QueuedOfflineAction action);
  Future<void> clearAll();
}

class LocalOfflineQueueStore implements OfflineQueueStore {
  static const _key = 'alongside_offline_queue_v1';

  @override
  Future<List<QueuedOfflineAction>> listPending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => QueuedOfflineAction.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> enqueue(QueuedOfflineAction action) async {
    try {
      final current = await listPending();
      final next = [...current, action];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(next.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }

  @override
  Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}

class InMemoryOfflineQueueStore implements OfflineQueueStore {
  final List<QueuedOfflineAction> _items = [];

  @override
  Future<List<QueuedOfflineAction>> listPending() async =>
      List.unmodifiable(_items);

  @override
  Future<void> enqueue(QueuedOfflineAction action) async {
    _items.add(action);
  }

  @override
  Future<void> clearAll() async {
    _items.clear();
  }
}
