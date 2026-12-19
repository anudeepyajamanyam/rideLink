class RideGroup {
  const RideGroup({
    required this.id,
    required this.name,
    required this.code,
    required this.createdBy,
    required this.memberIds,
    required this.createdAt,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String code;
  final String createdBy;
  final List<String> memberIds;
  final DateTime createdAt;
  final bool isActive;

  RideGroup copyWith({
    String? id,
    String? name,
    String? code,
    String? createdBy,
    List<String>? memberIds,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return RideGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      createdBy: createdBy ?? this.createdBy,
      memberIds: memberIds ?? this.memberIds,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'createdBy': createdBy,
      'memberIds': memberIds,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  factory RideGroup.fromMap(Map<String, dynamic> map, {String? docId}) {
    return RideGroup(
      id: docId ?? (map['id'] as String? ?? ''),
      name: map['name'] as String? ?? 'Group Ride',
      code: map['code'] as String? ?? 'RIDE01',
      createdBy: map['createdBy'] as String? ?? '',
      memberIds: List<String>.from(map['memberIds'] as List? ?? const []),
      createdAt: map['createdAt'] != null
          ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
      isActive: map['isActive'] as bool? ?? true,
    );
  }
}
