import 'package:flutter/foundation.dart';

class SafetyReport {
  const SafetyReport({
    required this.id,
    required this.reporterUid,
    required this.reportedUid,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String reporterUid;
  final String reportedUid;
  final String reason;
  final DateTime createdAt;
}

class UnsafeSpotFlag {
  const UnsafeSpotFlag({
    required this.id,
    required this.lat,
    required this.lng,
    required this.note,
    required this.flaggedByUid,
    required this.createdAt,
  });

  final String id;
  final double lat;
  final double lng;
  final String note;
  final String flaggedByUid;
  final DateTime createdAt;
}

/// Manages block/mute/report, buddy pairing, women-only verification state
/// (phone OTP / community vouch — never storing gov ID), and unsafe-spot flags
/// with rate-limiting abuse protection.
class SafetyModerationService extends ChangeNotifier {
  final Set<String> _blockedUids = {};
  final Set<String> _mutedUids = {};
  final List<SafetyReport> _reports = [];
  final List<UnsafeSpotFlag> _unsafeSpots = [];
  final Map<String, DateTime> _lastFlagByUid = {};

  String? _buddyUid;
  String? get buddyUid => _buddyUid;

  bool _hideFromRiderList = false;
  bool get hideFromRiderList => _hideFromRiderList;

  bool _isVerifiedWoman = false;
  bool get isVerifiedWoman => _isVerifiedWoman;

  Set<String> get blockedUids => Set.unmodifiable(_blockedUids);
  Set<String> get mutedUids => Set.unmodifiable(_mutedUids);
  List<SafetyReport> get reports => List.unmodifiable(_reports);
  List<UnsafeSpotFlag> get unsafeSpots => List.unmodifiable(_unsafeSpots);

  void toggleBlock(String uid) {
    if (_blockedUids.contains(uid)) {
      _blockedUids.remove(uid);
    } else {
      _blockedUids.add(uid);
      _mutedUids.add(uid);
    }
    notifyListeners();
  }

  void toggleMute(String uid) {
    if (_mutedUids.contains(uid)) {
      _mutedUids.remove(uid);
    } else {
      _mutedUids.add(uid);
    }
    notifyListeners();
  }

  void submitReport({
    required String reporterUid,
    required String reportedUid,
    required String reason,
  }) {
    _reports.add(
      SafetyReport(
        id: 'rep_${DateTime.now().microsecondsSinceEpoch}',
        reporterUid: reporterUid,
        reportedUid: reportedUid,
        reason: reason.trim(),
        createdAt: DateTime.now(),
      ),
    );
    _blockedUids.add(reportedUid);
    notifyListeners();
  }

  void assignBuddy(String? uid) {
    _buddyUid = uid;
    notifyListeners();
  }

  void setHideFromRiderList(bool hide) {
    _hideFromRiderList = hide;
    notifyListeners();
  }

  /// Marks verified via phone OTP or community vouch (no government ID stored).
  void verifyWomanRider({required String method}) {
    _isVerifiedWoman = true;
    notifyListeners();
  }

  /// Rate-limited unsafe-spot flag (1 flag per 5 minutes per user) to prevent spam/abuse.
  bool flagUnsafeSpot({
    required String uid,
    required double lat,
    required double lng,
    required String note,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final last = _lastFlagByUid[uid];
    if (last != null && t.difference(last) < const Duration(minutes: 5)) {
      return false;
    }
    _lastFlagByUid[uid] = t;
    _unsafeSpots.add(
      UnsafeSpotFlag(
        id: 'flag_${t.microsecondsSinceEpoch}',
        lat: lat,
        lng: lng,
        note: note.trim(),
        flaggedByUid: uid,
        createdAt: t,
      ),
    );
    notifyListeners();
    return true;
  }

  void deleteAllLocalSafetyData() {
    _blockedUids.clear();
    _mutedUids.clear();
    _reports.clear();
    _unsafeSpots.clear();
    _buddyUid = null;
    _hideFromRiderList = false;
    _isVerifiedWoman = false;
    notifyListeners();
  }
}
