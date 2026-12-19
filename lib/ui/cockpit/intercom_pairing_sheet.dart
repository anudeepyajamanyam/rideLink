import 'package:flutter/material.dart';
import '../../services/audio_router_service.dart';

class _BrandGuide {
  const _BrandGuide({
    required this.brand,
    required this.step1,
    required this.step2,
  });

  final String brand;
  final String step1;
  final String step2;
}

class IntercomPairingSheet extends StatefulWidget {
  const IntercomPairingSheet({super.key, required this.audioRouter});

  final AudioRouterService audioRouter;

  @override
  State<IntercomPairingSheet> createState() => _IntercomPairingSheetState();
}

class _IntercomPairingSheetState extends State<IntercomPairingSheet> {
  static const _guides = [
    _BrandGuide(
      brand: 'Cardo',
      step1: 'Hold the Intercom / Mobile button for 5 seconds until LED flashes Red & Blue.',
      step2: 'Open Android Bluetooth settings, pair "Cardo Packtalk/Freecom", then tap Confirm.',
    ),
    _BrandGuide(
      brand: 'Sena',
      step1: 'Hold the Jog Dial or Phone button for 5–8 seconds until voice says "Phone Pairing".',
      step2: 'Pair your Sena headset in Bluetooth settings, then tap Confirm.',
    ),
    _BrandGuide(
      brand: 'EJEAS',
      step1: 'Hold Power/Intercom button for 5 seconds until Red & Blue LEDs alternate rapidly.',
      step2: 'Select "V6 / Q7 / EJEAS" in Bluetooth settings, then tap Confirm.',
    ),
    _BrandGuide(
      brand: 'BluArmor',
      step1: 'Press & hold Center button for 4 seconds until LED pulses Blue/Red.',
      step2: 'Pair "C30 / HS1 / BluArmor" in Bluetooth settings, then tap Confirm.',
    ),
    _BrandGuide(
      brand: 'Lexin',
      step1: 'Hold Power + Intercom buttons together until LED flashes Red & Blue.',
      step2: 'Pair "LX-B4FM / G16 / Lexin" in Bluetooth settings, then tap Confirm.',
    ),
    _BrandGuide(
      brand: 'Generic Bluetooth Headset',
      step1: 'Put your headset or helmet buds into Phone Pairing Mode (flashing Red/Blue).',
      step2: 'Pair it in Android Bluetooth settings, then tap Confirm below.',
    ),
  ];

  int _selectedIndex = 0;
  List<Map<String, dynamic>> _detected = const [];
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _scanConnected();
  }

  Future<void> _scanConnected() async {
    setState(() => _scanning = true);
    final list = await widget.audioRouter.detectConnectedBluetoothHeadsets();
    if (!mounted) return;
    setState(() {
      _detected = list;
      _scanning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guides[_selectedIndex];
    final saved = widget.audioRouter.savedHeadset;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF131822),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.headphones_rounded,
                    color: Color(0xFF10B981), size: 26),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Connect Helmet Intercom',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (saved != null)
                  TextButton(
                    onPressed: () async {
                      await widget.audioRouter.clearSavedHeadset();
                      if (mounted) setState(() {});
                    },
                    child: const Text(
                      'Forget',
                      style: TextStyle(color: Color(0xFFEF4444)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              '1. Select your intercom brand',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(_guides.length, (i) {
                final selected = i == _selectedIndex;
                return ChoiceChip(
                  label: Text(_guides[i].brand),
                  selected: selected,
                  selectedColor: const Color(0xFFF97316),
                  backgroundColor: const Color(0xFF1E2532),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : const Color(0xFFE2E8F0),
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => setState(() => _selectedIndex = i),
                );
              }),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1B2230),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2C3649)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${guide.brand} — 2-Step Phone Pairing',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFF97316),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _StepTile(number: '1', text: guide.step1),
                  const SizedBox(height: 8),
                  _StepTile(number: '2', text: guide.step2),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.audioRouter.openBluetoothSettings,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF475569)),
                    ),
                    icon: const Icon(Icons.settings_bluetooth_rounded),
                    label: const Text('Open Bluetooth Settings'),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  onPressed: _scanning ? null : _scanConnected,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(50, 50),
                    backgroundColor: const Color(0xFF1E293B),
                  ),
                  icon: _scanning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, color: Colors.white),
                ),
              ],
            ),
            if (_detected.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Detected Paired / Connected Headsets',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 8),
              ..._detected.map((d) {
                final name = d['name'] as String? ?? 'Bluetooth Intercom';
                final addr = d['id'] as String? ?? '';
                return Card(
                  color: const Color(0xFF1B2230),
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.bluetooth_audio_rounded,
                        color: Color(0xFF10B981)),
                    title: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      d['type'] as String? ?? 'Bluetooth SCO',
                      style: const TextStyle(color: Color(0xFF94A3B8)),
                    ),
                    trailing: FilledButton(
                      onPressed: () async {
                        await widget.audioRouter.saveHeadset(
                          SavedHeadsetGear(
                            name: name,
                            brand: guide.brand,
                            address: addr,
                          ),
                        );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Use'),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () async {
                await widget.audioRouter.saveHeadset(
                  SavedHeadsetGear(
                    name: _detected.isNotEmpty
                        ? (_detected.first['name'] as String? ?? guide.brand)
                        : guide.brand,
                    brand: guide.brand,
                    address: _detected.isNotEmpty
                        ? (_detected.first['id'] as String? ?? '')
                        : '',
                  ),
                );
                if (context.mounted) Navigator.pop(context);
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: const Color(0xFF10B981),
              ),
              icon: const Icon(Icons.check_circle_rounded),
              label: Text('Save & Route Audio to ${guide.brand}'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 11,
          backgroundColor: const Color(0xFFF97316),
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              color: Color(0xFFE2E8F0),
            ),
          ),
        ),
      ],
    );
  }
}
