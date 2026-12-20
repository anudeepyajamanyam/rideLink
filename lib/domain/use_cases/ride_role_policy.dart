import '../models/rider.dart';

enum RideAction {
  priorityTalk,
  endRide,
  handoverAdmin,
  addOrRemoveRider,
  assignSweep,
  dropPin,
  sendQuickPing,
}

/// Central role-based authorization policy for Alongside rooms.
///
/// Server-side Firestore/RTDB security rules mirror these exact checks so
/// privileged actions cannot be spoofed from a modified client.
class RideRolePolicy {
  const RideRolePolicy._();

  static bool canPerform(RiderRole role, RideAction action) {
    switch (action) {
      case RideAction.priorityTalk:
      case RideAction.endRide:
      case RideAction.handoverAdmin:
      case RideAction.addOrRemoveRider:
      case RideAction.assignSweep:
        return role == RiderRole.lead;
      case RideAction.dropPin:
      case RideAction.sendQuickPing:
        return true;
    }
  }

  /// Hands over leader role from [currentLeader] to [targetUid] within [members].
  /// Throws [StateError] if caller is not the current leader or target is missing.
  static List<Rider> handoverLeader({
    required List<Rider> members,
    required Rider currentLeader,
    required String targetUid,
  }) {
    if (!canPerform(currentLeader.role, RideAction.handoverAdmin)) {
      throw StateError('Only the ride leader can hand over admin rights.');
    }
    if (!members.any((m) => m.uid == targetUid)) {
      throw StateError('Target rider is not in this ride.');
    }
    if (targetUid == currentLeader.uid) return members;

    return members.map((m) {
      if (m.uid == currentLeader.uid) return m.copyWith(role: RiderRole.member);
      if (m.uid == targetUid) return m.copyWith(role: RiderRole.lead);
      return m;
    }).toList();
  }
}
