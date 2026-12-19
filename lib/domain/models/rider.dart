enum RiderRole {
  lead('Lead'),
  sweep('Sweep'),
  member('Rider');

  const RiderRole(this.label);
  final String label;
}

class Rider {
  const Rider({
    required this.uid,
    required this.displayName,
    required this.bikeName,
    required this.intercomBrand,
    required this.lat,
    required this.lng,
    this.speedKmh = 0,
    this.heading = 0,
    this.isSpeaking = false,
    this.isMuted = false,
    this.isConnected = true,
    this.isCurrentUser = false,
    this.batteryPercent = 100,
    this.role = RiderRole.member,
    this.updatedAt,
  });

  final String uid;
  final String displayName;
  final String bikeName;
  final String intercomBrand;
  final double lat;
  final double lng;
  final double speedKmh;
  final double heading;
  final bool isSpeaking;
  final bool isMuted;
  final bool isConnected;
  final bool isCurrentUser;
  final int batteryPercent;
  final RiderRole role;
  final DateTime? updatedAt;

  bool get isMoving => speedKmh > 3.0;

  bool isSignalStale([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final last = updatedAt;
    if (last == null) return false;
    return ref.difference(last).inSeconds > 45;
  }

  Rider copyWith({
    String? uid,
    String? displayName,
    String? bikeName,
    String? intercomBrand,
    double? lat,
    double? lng,
    double? speedKmh,
    double? heading,
    bool? isSpeaking,
    bool? isMuted,
    bool? isConnected,
    bool? isCurrentUser,
    int? batteryPercent,
    RiderRole? role,
    DateTime? updatedAt,
  }) {
    return Rider(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      bikeName: bikeName ?? this.bikeName,
      intercomBrand: intercomBrand ?? this.intercomBrand,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      speedKmh: speedKmh ?? this.speedKmh,
      heading: heading ?? this.heading,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      isMuted: isMuted ?? this.isMuted,
      isConnected: isConnected ?? this.isConnected,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      role: role ?? this.role,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'bikeName': bikeName,
      'intercomBrand': intercomBrand,
      'lat': lat,
      'lng': lng,
      'speedKmh': speedKmh,
      'heading': heading,
      'isSpeaking': isSpeaking,
      'isMuted': isMuted,
      'isConnected': isConnected,
      'batteryPercent': batteryPercent,
      'role': role.name,
      'updatedAt': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  factory Rider.fromMap(Map<String, dynamic> map, {String? currentUserId}) {
    final uid = map['uid'] as String? ?? '';
    final roleName = map['role'] as String? ?? 'member';
    final role = RiderRole.values.firstWhere(
      (r) => r.name == roleName,
      orElse: () => RiderRole.member,
    );
    return Rider(
      uid: uid,
      displayName: map['displayName'] as String? ?? 'Rider',
      bikeName: map['bikeName'] as String? ?? 'Motorcycle',
      intercomBrand: map['intercomBrand'] as String? ?? 'Bluetooth Headset',
      lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
      speedKmh: (map['speedKmh'] as num?)?.toDouble() ?? 0.0,
      heading: (map['heading'] as num?)?.toDouble() ?? 0.0,
      isSpeaking: map['isSpeaking'] as bool? ?? false,
      isMuted: map['isMuted'] as bool? ?? false,
      isConnected: map['isConnected'] as bool? ?? true,
      isCurrentUser: currentUserId != null && uid == currentUserId,
      batteryPercent: (map['batteryPercent'] as num?)?.toInt() ?? 100,
      role: role,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString())
          : null,
    );
  }
}
