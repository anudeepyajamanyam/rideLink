import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/models/garage_item.dart';

/// Firestore-backed scheduled rides repository (create, RSVP, invite link, join-in-progress).
/// Contains NO hardcoded sample rides (zero demo Coorg ride in production).
abstract class ScheduledRidesRepository {
  Stream<List<ScheduledRide>> watchUpcomingRides();
  Future<String> createScheduledRide({
    required String title,
    required DateTime startTime,
    required String meetPoint,
    required String hostUid,
  });
  Future<void> toggleRsvp({
    required String rideId,
    required String uid,
    required bool isGoing,
  });
  String buildInviteLink({
    required String appDomain,
    required String rideId,
  });
}

class FirestoreScheduledRidesRepository implements ScheduledRidesRepository {
  FirestoreScheduledRidesRepository({required FirebaseFirestore firestore})
      : _firestore = firestore;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<ScheduledRide>> watchUpcomingRides() {
    return _firestore
        .collection('scheduled_rides')
        .orderBy('startTime')
        .snapshots()
        .map(
          (snap) => snap.docs.map((doc) {
            final d = doc.data();
            final rsvps = (d['rsvpUids'] as List? ?? const []).cast<String>();
            return ScheduledRide(
              id: doc.id,
              title: d['title'] as String? ?? 'Group Ride',
              startTime:
                  (d['startTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
              meetPoint: d['meetPoint'] as String? ?? '',
              rsvpCount: rsvps.length,
            );
          }).toList(),
        );
  }

  @override
  Future<String> createScheduledRide({
    required String title,
    required DateTime startTime,
    required String meetPoint,
    required String hostUid,
  }) async {
    final ref = await _firestore.collection('scheduled_rides').add({
      'title': title.trim(),
      'startTime': Timestamp.fromDate(startTime),
      'meetPoint': meetPoint.trim(),
      'hostUid': hostUid,
      'rsvpUids': [hostUid],
      'status': 'scheduled',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  @override
  Future<void> toggleRsvp({
    required String rideId,
    required String uid,
    required bool isGoing,
  }) async {
    final ref = _firestore.collection('scheduled_rides').doc(rideId);
    await ref.update({
      'rsvpUids': isGoing
          ? FieldValue.arrayUnion([uid])
          : FieldValue.arrayRemove([uid]),
    });
  }

  @override
  String buildInviteLink({
    required String appDomain,
    required String rideId,
  }) =>
      'https://$appDomain/join?scheduled=$rideId';
}
