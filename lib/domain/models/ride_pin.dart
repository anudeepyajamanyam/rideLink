enum RidePinType {
  fuel('Fuel Stop'),
  rest('Rest / Chai'),
  hazard('Road Hazard'),
  regroup('Regroup Here'),
  sos('SOS Alert');

  const RidePinType(this.label);
  final String label;
}

class RidePin {
  const RidePin({
    required this.id,
    required this.type,
    required this.label,
    required this.lat,
    required this.lng,
    required this.createdBy,
    required this.createdByName,
    required this.createdAt,
  });

  final String id;
  final RidePinType type;
  final String label;
  final double lat;
  final double lng;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'label': label,
      'lat': lat,
      'lng': lng,
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory RidePin.fromMap(Map<String, dynamic> map) {
    final typeName = map['type'] as String? ?? 'regroup';
    final pinType = RidePinType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => RidePinType.regroup,
    );
    return RidePin(
      id: map['id'] as String? ?? '',
      type: pinType,
      label: map['label'] as String? ?? pinType.label,
      lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
      createdBy: map['createdBy'] as String? ?? '',
      createdByName: map['createdByName'] as String? ?? 'Rider',
      createdAt: map['createdAt'] != null
          ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}
