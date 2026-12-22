import 'dart:convert';

class EmergencyContact {
  const EmergencyContact({
    required this.name,
    required this.phone,
    this.relation = 'Family',
  });

  final String name;
  final String phone;
  final String relation;

  Map<String, dynamic> toMap() => {
        'name': name,
        'phone': phone,
        'relation': relation,
      };

  factory EmergencyContact.fromMap(Map<String, dynamic> map) {
    return EmergencyContact(
      name: map['name'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      relation: map['relation'] as String? ?? 'Family',
    );
  }
}

/// Stored locally on device; only shared in an SOS alert if [shareOnSos] is true.
class EmergencyCard {
  const EmergencyCard({
    this.fullName = '',
    this.bloodGroup = '',
    this.allergies = '',
    this.medicalNotes = '',
    this.contacts = const [],
    this.shareOnSos = true,
    this.showOnLockScreen = false,
  });

  final String fullName;
  final String bloodGroup;
  final String allergies;
  final String medicalNotes;
  final List<EmergencyContact> contacts;
  final bool shareOnSos;
  final bool showOnLockScreen;

  EmergencyCard copyWith({
    String? fullName,
    String? bloodGroup,
    String? allergies,
    String? medicalNotes,
    List<EmergencyContact>? contacts,
    bool? shareOnSos,
    bool? showOnLockScreen,
  }) {
    return EmergencyCard(
      fullName: fullName ?? this.fullName,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      allergies: allergies ?? this.allergies,
      medicalNotes: medicalNotes ?? this.medicalNotes,
      contacts: contacts ?? this.contacts,
      shareOnSos: shareOnSos ?? this.shareOnSos,
      showOnLockScreen: showOnLockScreen ?? this.showOnLockScreen,
    );
  }

  String toSosSummary() {
    if (!shareOnSos) return '';
    final parts = <String>[
      if (fullName.trim().isNotEmpty) 'Rider: $fullName',
      if (bloodGroup.trim().isNotEmpty) 'Blood: ${bloodGroup.trim()}',
      if (allergies.trim().isNotEmpty && allergies.toLowerCase() != 'none')
        'Allergies: $allergies',
      if (medicalNotes.trim().isNotEmpty) 'Notes: $medicalNotes',
    ];
    return parts.join(' | ');
  }

  Map<String, dynamic> toMap() => {
        'fullName': fullName,
        'bloodGroup': bloodGroup,
        'allergies': allergies,
        'medicalNotes': medicalNotes,
        'contacts': contacts.map((c) => c.toMap()).toList(),
        'shareOnSos': shareOnSos,
        'showOnLockScreen': showOnLockScreen,
      };

  factory EmergencyCard.fromMap(Map<String, dynamic> map) {
    final rawContacts = map['contacts'] as List? ?? const [];
    return EmergencyCard(
      fullName: map['fullName'] as String? ?? '',
      bloodGroup: map['bloodGroup'] as String? ?? '',
      allergies: map['allergies'] as String? ?? '',
      medicalNotes: map['medicalNotes'] as String? ?? '',
      contacts: rawContacts
          .map((e) => EmergencyContact.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      shareOnSos: map['shareOnSos'] as bool? ?? true,
      showOnLockScreen: map['showOnLockScreen'] as bool? ?? false,
    );
  }

  String toJsonString() => jsonEncode(toMap());

  factory EmergencyCard.fromJsonString(String raw) {
    return EmergencyCard.fromMap(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }
}
