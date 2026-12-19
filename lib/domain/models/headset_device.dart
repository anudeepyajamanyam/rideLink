class HeadsetDevice {
  const HeadsetDevice({
    required this.id,
    required this.name,
    required this.type,
    this.brandHint = 'Universal BT',
    this.isSco = true,
    this.isConnected = false,
    this.isPaired = false,
    this.batteryPercent,
  });

  final String id;
  final String name;
  final String type;
  final String brandHint;
  final bool isSco;
  final bool isConnected;
  final bool isPaired;
  final int? batteryPercent;

  HeadsetDevice copyWith({
    String? id,
    String? name,
    String? type,
    String? brandHint,
    bool? isSco,
    bool? isConnected,
    bool? isPaired,
    int? batteryPercent,
  }) {
    return HeadsetDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      brandHint: brandHint ?? this.brandHint,
      isSco: isSco ?? this.isSco,
      isConnected: isConnected ?? this.isConnected,
      isPaired: isPaired ?? this.isPaired,
      batteryPercent: batteryPercent ?? this.batteryPercent,
    );
  }

  /// Demo / fallback catalog of popular rider intercoms shown when running
  /// without physical Bluetooth hardware (e.g., emulator or Demo Mode).
  static const List<HeadsetDevice> demoCatalog = [
    HeadsetDevice(
      id: 'demo_cardo_edge',
      name: 'Cardo Packtalk Edge',
      type: 'DMC / HFP Intercom',
      brandHint: 'Cardo',
      isPaired: true,
      isConnected: true,
      batteryPercent: 86,
    ),
    HeadsetDevice(
      id: 'demo_sena_50s',
      name: 'Sena 50S Mesh',
      type: 'Mesh / HFP Intercom',
      brandHint: 'Sena',
      isPaired: true,
      batteryPercent: 72,
    ),
    HeadsetDevice(
      id: 'demo_bluarmor_c30',
      name: 'BluArmor C30',
      type: 'BLE / HFP Intercom',
      brandHint: 'BluArmor',
      isPaired: false,
      batteryPercent: 91,
    ),
    HeadsetDevice(
      id: 'demo_freedconn_fx',
      name: 'FreedConn FX Pro',
      type: 'BT 5.1 Intercom',
      brandHint: 'FreedConn',
      isPaired: false,
      batteryPercent: 64,
    ),
    HeadsetDevice(
      id: 'demo_sena_30k',
      name: 'Sena 30K',
      type: 'Mesh / HFP Intercom',
      brandHint: 'Sena',
      isPaired: false,
      batteryPercent: 79,
    ),
    HeadsetDevice(
      id: 'demo_cardo_spirit',
      name: 'Cardo Spirit HD',
      type: 'HFP Intercom',
      brandHint: 'Cardo',
      isPaired: false,
      batteryPercent: 94,
    ),
  ];

  static String detectBrandHint(String deviceName) {
    final lower = deviceName.toLowerCase();
    if (lower.contains('cardo') || lower.contains('packtalk') || lower.contains('spirit')) {
      return 'Cardo';
    }
    if (lower.contains('sena') || lower.contains('50s') || lower.contains('30k') || lower.contains('spider')) {
      return 'Sena';
    }
    if (lower.contains('freedconn') || lower.contains('fx') || lower.contains('ky')) {
      return 'FreedConn';
    }
    if (lower.contains('bluarmor') || lower.contains('c30') || lower.contains('hs1')) {
      return 'BluArmor';
    }
    if (lower.contains('airpods') || lower.contains('jbl') || lower.contains('sony')) {
      return 'BT Audio';
    }
    return 'Universal BT';
  }
}
