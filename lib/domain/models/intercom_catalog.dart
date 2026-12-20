class SupportedIntercomSpec {
  const SupportedIntercomSpec({
    required this.brand,
    required this.models,
    required this.protocols,
    required this.pairingSteps,
    required this.notes,
  });

  final String brand;
  final List<String> models;
  final List<String> protocols;
  final String pairingSteps;
  final String notes;
}

/// Comprehensive catalog of helmet intercoms & how Alongside bridges them.
/// Proprietary RF mesh (DMC / Mesh 2.0 / RideGrid) is closed-source; Alongside
/// bridges every brand universally via Phone HFP/SCO + WebRTC, and documents
/// OBI (Open Bluetooth Intercom) for direct Cardo/Midland/Uclear pairing.
class IntercomCatalog {
  const IntercomCatalog._();

  static const List<SupportedIntercomSpec> supported = [
    SupportedIntercomSpec(
      brand: 'Cardo',
      models: ['Packtalk Edge', 'Packtalk Neo', 'Packtalk Pro', 'Freecom 4X', 'Spirit HD'],
      protocols: ['Alongside Phone Bridge (HFP/SCO)', 'OBI (Open Bluetooth Intercom)', 'BLE'],
      pairingSteps:
          'Turn unit ON → Hold Phone button for 5 sec until LED flashes Red & Blue → Pair in Android Bluetooth.',
      notes: 'Latest firmware also supports OBI & direct Sena Bluetooth bridging.',
    ),
    SupportedIntercomSpec(
      brand: 'Sena',
      models: ['50S', '50R', '30K', '20S EVO', 'Spider ST1 / RT1', 'SF4'],
      protocols: ['Alongside Phone Bridge (HFP/SCO)', 'Universal HFP', 'BLE'],
      pairingSteps:
          'Hold Jog Dial + Phone button for 5 sec (or tap Configuration → Phone Pairing) until Red/Blue flash → Pair in Android Bluetooth.',
      notes: 'Wave-style cellular bridging lets Sena talk with any other brand via Alongside.',
    ),
    SupportedIntercomSpec(
      brand: 'BluArmor',
      models: ['C30', 'C50', 'C50 Pro', 'HS1'],
      protocols: ['Alongside Phone Bridge (HFP/SCO)', 'BLE Audio'],
      pairingSteps:
          'Power ON → Hold Main button 5 sec into Bluetooth pairing mode → Connect in Android Bluetooth.',
      notes: 'Works seamlessly through Alongside without needing RideGrid on non-BluArmor bikes.',
    ),
    SupportedIntercomSpec(
      brand: 'FreedConn',
      models: ['FX Pro', 'FX', 'KY Pro', 'T-Com VB', 'R1 Plus'],
      protocols: ['Alongside Phone Bridge (HFP/SCO)', 'Universal HFP'],
      pairingSteps:
          'From OFF, hold Power/Multifunction button 6–7 sec until Red & Blue flash rapidly → Pair in Android Bluetooth.',
      notes: 'Reliable mono/stereo HFP bridge through Alongside group voice.',
    ),
    SupportedIntercomSpec(
      brand: 'Midland & Uclear',
      models: ['Midland BTR1 Advanced', 'BT Rush', 'Uclear Motion Infinity'],
      protocols: ['Alongside Phone Bridge (HFP/SCO)', 'OBI (Open Bluetooth Intercom)'],
      pairingSteps:
          'Hold Up/Phone button 5 sec for Phone Pairing → Select in Android Bluetooth.',
      notes: 'Founding OBI partners — native cross-brand pairing with Cardo & Midland.',
    ),
    SupportedIntercomSpec(
      brand: 'Lexin, Parani & Ejeas',
      models: ['Lexin B4FM / GTX', 'Parani M10 / A10', 'Ejeas V6 Pro / Q7'],
      protocols: ['Alongside Phone Bridge (HFP/SCO)', 'Universal HFP'],
      pairingSteps:
          'Hold Power/Intercom button 5 sec until alternating Red/Blue LED → Pair in Android Bluetooth.',
      notes: 'Budget intercoms without mesh can still join unlimited-range Alongside groups.',
    ),
    SupportedIntercomSpec(
      brand: 'Wired / TWS Earbuds',
      models: ['Any Wired Mic', 'AirPods', 'Sony / JBL / OnePlus Buds'],
      protocols: ['Phone Mic / HFP / A2DP'],
      pairingSteps:
          'Plug in wired earphones or connect TWS earbuds, then tap Phone / Earbuds in Audio Route.',
      notes: 'No helmet intercom required — ride in the same voice room.',
    ),
  ];
}
