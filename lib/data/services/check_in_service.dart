import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../core/security/secure_kv_store.dart';
import '../../domain/models/emergency_card.dart';
import 'sos_service.dart';

class CheckInTimerState {
  const CheckInTimerState({
    required this.deadline,
    required this.destinationLabel,
    required this.isActive,
    this.escalated = false,
  });

  final DateTime deadline;
  final String destinationLabel;
  final bool isActive;
  final bool escalated;

  Map<String, dynamic> toJson() => {
        'deadline': deadline.toIso8601String(),
        'destinationLabel': destinationLabel,
        'isActive': isActive,
        'escalated': escalated,
      };

  factory CheckInTimerState.fromJson(Map<String, dynamic> map) {
    return CheckInTimerState(
      deadline: DateTime.tryParse(map['deadline']?.toString() ?? '') ??
          DateTime.now(),
      destinationLabel: map['destinationLabel'] as String? ?? 'destination',
      isActive: map['isActive'] as bool? ?? false,
      escalated: map['escalated'] as bool? ?? false,
    );
  }
}

/// Schedules a safety check-in ("Alert my contact if I'm not at destination by 7 PM")
/// persisted across process death via [SecureKvStore] and backed by Android
/// `AlarmManager` exact alarms.
class CheckInService {
  CheckInService({
    required SosService sosService,
    FlutterLocalNotificationsPlugin? notifications,
    SecureKvStore? store,
    MethodChannel? channel,
  })  : _sosService = sosService,
        _notifications = notifications,
        _store = store ?? AndroidSecureKvStore(),
        _channel = channel ?? const MethodChannel('app.alongside.mobile/audio');

  static const _storageKey = 'alongside_active_checkin_v1';

  final SosService _sosService;
  final FlutterLocalNotificationsPlugin? _notifications;
  final SecureKvStore _store;
  final MethodChannel _channel;

  Timer? _timer;
  CheckInTimerState? _state;
  CheckInTimerState? get state => _state;

  /// Restores any persisted check-in after app restart / process death.
  Future<CheckInTimerState?> restorePersistedState() async {
    final raw = await _store.read(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final restored = CheckInTimerState.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      _state = restored;
      return restored;
    } catch (_) {
      return null;
    }
  }

  Future<void> startCheckIn({
    required DateTime deadline,
    required String destinationLabel,
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    void Function(CheckInTimerState)? onEscalated,
  }) async {
    _timer?.cancel();
    _state = CheckInTimerState(
      deadline: deadline,
      destinationLabel: destinationLabel,
      isActive: true,
    );
    await _store.write(_storageKey, jsonEncode(_state!.toJson()));

    // Schedule OS-level AlarmManager exact alarm so it survives process death.
    try {
      await _channel.invokeMethod<bool>('scheduleCheckInAlarm', {
        'triggerAtMillis': deadline.millisecondsSinceEpoch,
        'destination': destinationLabel,
      });
    } on PlatformException {
      // Fall back to in-process timer.
    } on MissingPluginException {
      // Headless unit tests.
    }

    final delay = deadline.difference(DateTime.now());
    final wait = delay.isNegative ? Duration.zero : delay;
    _timer = Timer(wait, () async {
      await _escalate(
        riderName: riderName,
        lat: lat,
        lng: lng,
        card: card,
      );
      if (_state != null) {
        onEscalated?.call(_state!);
      }
    });
  }

  Future<void> _escalate({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
  }) async {
    try {
      await _notifications?.show(
        8001,
        'Alongside Check-In Overdue',
        'No check-in at ${_state?.destinationLabel ?? 'destination'}. Notifying emergency contact.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'alongside_checkin',
            'Safety Check-In',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}

    await _sosService.sendSosAlert(
      riderName: riderName,
      lat: lat,
      lng: lng,
      card: card,
      silent: true,
    );

    if (_state != null) {
      _state = CheckInTimerState(
        deadline: _state!.deadline,
        destinationLabel: _state!.destinationLabel,
        isActive: false,
        escalated: true,
      );
      await _store.write(_storageKey, jsonEncode(_state!.toJson()));
    }
  }

  Future<void> markArrivedSafe() async {
    _timer?.cancel();
    _timer = null;
    _state = null;
    await _store.delete(_storageKey);
    try {
      await _channel.invokeMethod<bool>('cancelCheckInAlarm');
    } on PlatformException {
      // Ignore.
    } on MissingPluginException {
      // Ignore.
    }
  }

  void dispose() {
    _timer?.cancel();
  }
}
