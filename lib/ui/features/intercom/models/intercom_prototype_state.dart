import 'package:flutter/foundation.dart';

enum IntercomMode { setup, ride }

enum IntercomRoomType {
  rideRoom('Ride room'),
  subChannel('Sub-channel');

  const IntercomRoomType(this.label);
  final String label;
}

enum IntercomRole {
  leader('Leader'),
  sweep('Sweep'),
  member('Member');

  const IntercomRole(this.label);
  final String label;
}

enum MusicDuckLevel {
  low('Low', 15),
  medium('Medium', 25),
  high('High', 45);

  const MusicDuckLevel(this.label, this.percent);
  final String label;
  final int percent;
}

class IntercomRoomSlot {
  const IntercomRoomSlot({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    this.isLive = false,
    this.unreadAlerts = 0,
  });

  final String id;
  final String name;
  final String code;
  final IntercomRoomType type;
  final bool isLive;
  final int unreadAlerts;

  IntercomRoomSlot copyWith({
    bool? isLive,
    int? unreadAlerts,
  }) {
    return IntercomRoomSlot(
      id: id,
      name: name,
      code: code,
      type: type,
      isLive: isLive ?? this.isLive,
      unreadAlerts: unreadAlerts ?? this.unreadAlerts,
    );
  }
}

/// Manages the Alongside Intercom Prototype modules (Setup/Ride modes,
/// multi-room standby tabs up to 3 rooms, quick checks, role, safety,
/// reminders, and voice/music preferences).
class IntercomPrototypeController extends ChangeNotifier {
  static const int maxRooms = 3;

  IntercomMode _mode = IntercomMode.setup;
  IntercomMode get mode => _mode;

  final List<IntercomRoomSlot> _rooms = [];
  List<IntercomRoomSlot> get rooms => List.unmodifiable(_rooms);

  IntercomRoomSlot? get liveRoom {
    for (final r in _rooms) {
      if (r.isLive) return r;
    }
    return null;
  }

  IntercomRole _role = IntercomRole.member;
  IntercomRole get role => _role;

  // Quick check
  bool _micTestOk = false;
  bool get micTestOk => _micTestOk;
  bool _networkTestOk = false;
  bool get networkTestOk => _networkTestOk;

  // Safety
  bool _crashDetection = true;
  bool get crashDetection => _crashDetection;
  String _stragglerDistance = '1 km';
  String get stragglerDistance => _stragglerDistance;
  bool _quietSos = true;
  bool get quietSos => _quietSos;

  // Reminders
  String _reminderInterval = '2 hrs';
  String get reminderInterval => _reminderInterval;

  // Voice & music
  bool _openMic = true;
  bool get openMic => _openMic;
  bool _duckMusic = true;
  bool get duckMusic => _duckMusic;
  MusicDuckLevel _duckLevel = MusicDuckLevel.medium;
  MusicDuckLevel get duckLevel => _duckLevel;
  bool _windFilter = true;
  bool get windFilter => _windFilter;
  bool _spokenUpdates = true;
  bool get spokenUpdates => _spokenUpdates;
  bool _voiceCommands = false;
  bool get voiceCommands => _voiceCommands;
  bool _navPriority = true;
  bool get navPriority => _navPriority;

  // Ride mode
  bool _isPrivateChannel = false;
  bool get isPrivateChannel => _isPrivateChannel;
  bool _priorityTalk = false;
  bool get priorityTalk => _priorityTalk;
  bool _isMutedInRide = false;
  bool get isMutedInRide => _isMutedInRide;
  String _navBannerText = 'Ready · waiting for route cue';
  String get navBannerText => _navBannerText;
  double _dataUsedMb = 0.0;
  double get dataUsedMb => _dataUsedMb;

  bool setMode(IntercomMode next, {required bool hasActiveRoom}) {
    if (next == IntercomMode.ride && !hasActiveRoom && _rooms.isEmpty) {
      return false;
    }
    _mode = next;
    notifyListeners();
    return true;
  }

  /// Adds a room (up to [maxRooms]) and sets it live. Returns false if full.
  bool addRoom({
    required String name,
    required String code,
    IntercomRoomType type = IntercomRoomType.rideRoom,
  }) {
    if (_rooms.length >= maxRooms) return false;
    for (var i = 0; i < _rooms.length; i++) {
      _rooms[i] = _rooms[i].copyWith(isLive: false);
    }
    _rooms.add(
      IntercomRoomSlot(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.trim().isEmpty ? 'Ride room' : name.trim(),
        code: code,
        type: type,
        isLive: true,
      ),
    );
    notifyListeners();
    return true;
  }

  /// Switches the live room by index and automatically mutes mic for safety.
  bool switchRoom(int index) {
    if (index < 0 || index >= _rooms.length) return false;
    for (var i = 0; i < _rooms.length; i++) {
      _rooms[i] = _rooms[i].copyWith(
        isLive: i == index,
        unreadAlerts: i == index ? 0 : _rooms[i].unreadAlerts,
      );
    }
    _isMutedInRide = true;
    notifyListeners();
    return true;
  }

  void leaveLiveRoom() {
    final idx = _rooms.indexWhere((r) => r.isLive);
    if (idx < 0) return;
    _rooms.removeAt(idx);
    if (_rooms.isNotEmpty) {
      _rooms[0] = _rooms[0].copyWith(isLive: true, unreadAlerts: 0);
    } else {
      _mode = IntercomMode.setup;
    }
    notifyListeners();
  }

  void syncExternalRoom({required String name, required String code}) {
    if (_rooms.any((r) => r.code == code)) return;
    if (_rooms.length < maxRooms) {
      addRoom(name: name, code: code);
    }
  }

  void setRole(IntercomRole next) {
    _role = next;
    if (next != IntercomRole.leader) {
      _priorityTalk = false;
    }
    notifyListeners();
  }

  bool togglePriorityTalk() {
    if (_role != IntercomRole.leader) return false;
    _priorityTalk = !_priorityTalk;
    notifyListeners();
    return true;
  }

  void setMutedInRide(bool muted) {
    _isMutedInRide = muted;
    notifyListeners();
  }

  void setPrivateChannel(bool isPrivate) {
    _isPrivateChannel = isPrivate;
    notifyListeners();
  }

  void markMicTestPassed() {
    _micTestOk = true;
    notifyListeners();
  }

  void markNetworkTestPassed() {
    _networkTestOk = true;
    notifyListeners();
  }

  void setCrashDetection(bool value) {
    _crashDetection = value;
    notifyListeners();
  }

  void setStragglerDistance(String value) {
    _stragglerDistance = value;
    notifyListeners();
  }

  void setQuietSos(bool value) {
    _quietSos = value;
    notifyListeners();
  }

  void setReminderInterval(String value) {
    _reminderInterval = value;
    notifyListeners();
  }

  void setOpenMic(bool value) {
    _openMic = value;
    notifyListeners();
  }

  void setDuckMusic(bool value) {
    _duckMusic = value;
    notifyListeners();
  }

  void setDuckLevel(MusicDuckLevel level) {
    _duckLevel = level;
    notifyListeners();
  }

  void setWindFilter(bool value) {
    _windFilter = value;
    notifyListeners();
  }

  void setSpokenUpdates(bool value) {
    _spokenUpdates = value;
    notifyListeners();
  }

  void setVoiceCommands(bool value) {
    _voiceCommands = value;
    notifyListeners();
  }

  void setNavPriority(bool value) {
    _navPriority = value;
    notifyListeners();
  }

  void setRealDataUsedMb(double mb) {
    _dataUsedMb = mb < 0 ? 0 : mb;
    notifyListeners();
  }

  void setBanner(String message) {
    _navBannerText = message;
    notifyListeners();
  }
}
