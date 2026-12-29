import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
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

/// App-level safety check-in service ("Alert if I'm not at destination by 7 PM")
/// persisted across process death via [SecureKvStore] and backed by Android
/// `AlarmManager` exact alarms.
class CheckInService extends ChangeNotifier {
  CheckInService({
    required SosService sosService,
    FlutterLocalNotificationsPlugin? notifications,
    SecureKvStore? store,
    MethodChannel? channel,
    Future<SosDispatchResult?> Function({bool silent})? onEscalateSos,
  })  : _sosService = sosService,
        _notifications = notifications,
        _store = store ?? AndroidSecureKvStore(),
        _channel = channel ?? const MethodChannel('app.alongside.mobile/audio'),
        _onEscalateSos = onEscalateSos;

  static const _storageKey = 'alongside_active_checkin_v1';
  static const _alarmChannelId = 'alongside_checkin_alarm';

  final SosService _sosService;
  final FlutterLocalNotificationsPlugin? _notifications;
  final SecureKvStore _store;
  final MethodChannel _channel;
  Future<SosDispatchResult?> Function({bool silent})? _onEscalateSos;

  Timer? _timer;
  bool _notificationsInitialized = false;
  CheckInTimerState? _state;
  CheckInTimerState? get state => _state;
  SosDispatchResult? _lastEscalationResult;
  SosDispatchResult? get lastEscalationResult => _lastEscalationResult;

  /// Allows wiring the shared app-level SOS callback after both services exist.
  void setEscalationHandler(
    Future<SosDispatchResult?> Function({bool silent}) handler,
  ) {
    _onEscalateSos = handler;
  }

  Future<void> initializeNotifications() async {
    if (_notificationsInitialized) return;
    final plugin = _notifications;
    if (plugin == null) return;
    try {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await plugin.initialize(initSettings);
      _notificationsInitialized = true;
    } catch (_) {
      // Safe no-op in headless widget tests.
    }
  }

  /// Restores any persisted check-in after app restart / process death.
  /// If an active check-in is still in the future, re-arms the in-process timer.
  /// If its deadline already passed, marks it overdue and notifies immediately.
  Future<CheckInTimerState?> restorePersistedState({
    String riderName = 'Rider',
    double lat = 0,
    double lng = 0,
    EmergencyCard card = const EmergencyCard(),
  }) async {
    await initializeNotifications();
    final raw = await _store.read(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final restored = CheckInTimerState.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      _state = restored;
      if (restored.isActive && !restored.escalated) {
        final remaining = restored.deadline.difference(DateTime.now());
        if (remaining.isNegative) {
          await _escalate(
            riderName: riderName,
            lat: lat,
            lng: lng,
            card: card,
          );
        } else {
          _timer?.cancel();
          _timer = Timer(remaining, () async {
            await _escalate(
              riderName: riderName,
              lat: lat,
              lng: lng,
              card: card,
            );
          });
        }
      }
      notifyListeners();
      return _state;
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
    await initializeNotifications();
    _timer?.cancel();
    _lastEscalationResult = null;
    _state = CheckInTimerState(
      deadline: deadline,
      destinationLabel: destinationLabel,
      isActive: true,
    );
    await _store.write(_storageKey, jsonEncode(_state!.toJson()));
    notifyListeners();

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
        'No arrival check-in at ${_state?.destinationLabel ?? 'destination'}. Tap to open Alongside and check your SOS status.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _alarmChannelId,
            'Safety Check-In Alarms',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}

    if (_onEscalateSos != null) {
      _lastEscalationResult = await _onEscalateSos!(silent: true);
    } else {
      _lastEscalationResult = await _sosService.sendSosAlert(
        riderName: riderName,
        lat: lat,
        lng: lng,
        card: card,
        silent: true,
      );
    }

    if (_state != null) {
      _state = CheckInTimerState(
        deadline: _state!.deadline,
        destinationLabel: _state!.destinationLabel,
        isActive: false,
        escalated: true,
      );
      await _store.write(_storageKey, jsonEncode(_state!.toJson()));
    }
    notifyListeners();
  }

  Future<void> markArrivedSafe() async {
    _timer?.cancel();
    _timer = null;
    _state = null;
    _lastEscalationResult = null;
    await _store.delete(_storageKey);
    try {
      await _channel.invokeMethod<bool>('cancelCheckInAlarm');
    } on PlatformException {
      // Ignore.
    } on MissingPluginException {
      // Ignore.
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
