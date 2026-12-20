import 'package:flutter/material.dart';
import '../../../../domain/models/intercom_catalog.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../view_models/intercom_view_model.dart';

class BluetoothWizardSheet extends StatefulWidget {
  const BluetoothWizardSheet({super.key, required this.viewModel});

  final IntercomViewModel viewModel;

  @override
  State<BluetoothWizardSheet> createState() => _BluetoothWizardSheetState();
}

class _BluetoothWizardSheetState extends State<BluetoothWizardSheet> {
  int _tab = 0; // 0 = Connect Device, 1 = Supported Intercoms & Protocols

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final headsets = viewModel.headsets;
        final selected = viewModel.selectedHeadset;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD5CFC4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Bluetooth & Intercoms',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2-Tab Switcher
                  Container(
                    height: 44,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AlongsideTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        _WizTab(
                          label: 'Connect Device',
                          selected: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                        ),
                        _WizTab(
                          label: 'Supported Models',
                          selected: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_tab == 0) ...[
                    _StepCard(
                      step: '1',
                      title: 'Pair your helmet intercom',
                      subtitle:
                          'Open Android Bluetooth and pair your headset (see Supported Models tab for button steps).',
                      action: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                          ),
                          onPressed: viewModel.openSystemBluetoothSettings,
                          icon: const Icon(Icons.bluetooth_rounded, size: 18),
                          label: const Text('Open Android Bluetooth Settings'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _StepCard(
                      step: '2',
                      title: 'Scan & route voice audio',
                      subtitle:
                          'Detects connected HFP/BLE headsets and nearby intercoms.',
                      action: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: viewModel.isScanning
                                  ? null
                                  : viewModel.scanForIntercoms,
                              icon: viewModel.isScanning
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.radar_rounded, size: 18),
                              label: Text(
                                viewModel.isScanning
                                    ? 'Scanning...'
                                    : 'Scan Bluetooth',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {
                              viewModel.usePhoneAudio();
                              Navigator.pop(context);
                            },
                            child: const Text('Phone Mic'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'AVAILABLE AUDIO DEVICES (${headsets.length})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: AlongsideTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (headsets.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.cardDark,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Text(
                          'No Bluetooth headset detected yet. Pair your intercom in Step 1, then tap Scan Bluetooth.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AlongsideTheme.textSecondary,
                          ),
                        ),
                      )
                    else
                      ...headsets.map((device) {
                        final isActive =
                            selected?.id == device.id && device.isConnected;
                        final avatarColor =
                            AlongsideTheme.avatarColorFor(device.brandHint);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AlongsideTheme.cardDark,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: AlongsideTheme.softShadow,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: avatarColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    device.brandHint.characters.first
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        device.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        '${device.brandHint} · ${device.type}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AlongsideTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TactileScale(
                                  onTap: () async {
                                    await viewModel.selectHeadset(device);
                                    if (context.mounted) Navigator.pop(context);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? AlongsideTheme.accentGreenSoft
                                          : AlongsideTheme.accentAmber,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Text(
                                      isActive ? 'Connected' : 'Connect',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isActive
                                            ? AlongsideTheme.accentGreen
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ] else ...[
                    const Text(
                      'All brands below connect via Alongside Phone Bridge (HFP/SCO). Cardo, Midland & Uclear also support OBI.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AlongsideTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...IntercomCatalog.supported.map(
                      (spec) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AlongsideTheme.cardDark,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: AlongsideTheme.softShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    spec.brand,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AlongsideTheme.accentGreenSoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      spec.protocols.first,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AlongsideTheme.accentGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Models: ${spec.models.join(', ')}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AlongsideTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'How to pair: ${spec.pairingSteps}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AlongsideTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WizTab extends StatelessWidget {
  const _WizTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AlongsideTheme.cardDark : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            boxShadow: selected ? AlongsideTheme.softShadow : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? AlongsideTheme.textPrimary
                  : AlongsideTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.action,
  });

  final String step;
  final String title;
  final String subtitle;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AlongsideTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AlongsideTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: AlongsideTheme.accentSoft,
                child: Text(
                  step,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AlongsideTheme.accentAmber,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: AlongsideTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          action,
        ],
      ),
    );
  }
}
