enum DocumentKind {
  rc('Registration (RC)'),
  insurance('Insurance'),
  puc('PUC Certificate'),
  license('Driving License');

  const DocumentKind(this.label);
  final String label;
}

class BikeDocument {
  const BikeDocument({
    required this.id,
    required this.kind,
    required this.referenceNumber,
    required this.expiresAt,
  });

  final String id;
  final DocumentKind kind;
  final String referenceNumber;
  final DateTime expiresAt;

  bool isExpiringSoon([DateTime? now]) {
    final ref = now ?? DateTime.now();
    return expiresAt.difference(ref).inDays <= 30;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'kind': kind.name,
        'referenceNumber': referenceNumber,
        'expiresAt': expiresAt.toIso8601String(),
      };

  factory BikeDocument.fromMap(Map<String, dynamic> map) {
    final kindName = map['kind'] as String? ?? 'rc';
    return BikeDocument(
      id: map['id'] as String? ?? '',
      kind: DocumentKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => DocumentKind.rc,
      ),
      referenceNumber: map['referenceNumber'] as String? ?? '',
      expiresAt: DateTime.tryParse(map['expiresAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class ServiceReminder {
  const ServiceReminder({
    required this.id,
    required this.title,
    required this.dueKm,
    this.completed = false,
  });

  final String id;
  final String title;
  final int dueKm;
  final bool completed;
}

class ScheduledRide {
  const ScheduledRide({
    required this.id,
    required this.title,
    required this.startTime,
    required this.meetPoint,
    this.rsvpCount = 1,
    this.isGoing = false,
  });

  final String id;
  final String title;
  final DateTime startTime;
  final String meetPoint;
  final int rsvpCount;
  final bool isGoing;

  ScheduledRide copyWith({int? rsvpCount, bool? isGoing}) {
    return ScheduledRide(
      id: id,
      title: title,
      startTime: startTime,
      meetPoint: meetPoint,
      rsvpCount: rsvpCount ?? this.rsvpCount,
      isGoing: isGoing ?? this.isGoing,
    );
  }
}
