import 'package:flutter/material.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../view_models/intercom_view_model.dart';

class BluetoothWizardSheet extends StatelessWidget {
  const BluetoothWizardSheet({super.key, required this.viewModel});

  final IntercomViewModel viewModel;

  @override
  Widget build(BuildContext context) {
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
                    'Bluetooth & Intercom Setup',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Bridge any Cardo, Sena, FreedConn, BluArmor, or earbuds into your group channel.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: RideLinkTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Step 1: Pair in Android Bluetooth
                  _StepCard(
                    step: '1',
                    title: 'Pair your helmet intercom',
                    subtitle:
                        'If not paired yet, open Android Bluetooth and pair your headset.',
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

                  // Step 2: Scan Paired & Nearby Audio
                  _StepCard(
                    step: '2',
                    title: 'Scan & connect audio',
                    subtitle:
                        'Finds connected HFP/BLE headsets and nearby intercoms.',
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

                  // Step 3: Detected Audio Devices
                  Text(
                    'AVAILABLE AUDIO DEVICES (${headsets.length})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: RideLinkTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (headsets.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RideLinkTheme.cardDark,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Text(
                        'No Bluetooth headset detected yet. Turn on your intercom, pair it in Step 1, then tap Scan Bluetooth.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: RideLinkTheme.textSecondary,
                        ),
                      ),
                    )
                  else
                    ...headsets.map((device) {
                      final isActive =
                          selected?.id == device.id && device.isConnected;
                      final avatarColor =
                          RideLinkTheme.avatarColorFor(device.brandHint);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: RideLinkTheme.cardDark,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: RideLinkTheme.softShadow,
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                        color: RideLinkTheme.textSecondary,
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
                                        ? RideLinkTheme.accentGreenSoft
                                        : RideLinkTheme.accentAmber,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text(
                                    isActive ? 'Connected' : 'Connect',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: isActive
                                          ? RideLinkTheme.accentGreen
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
                ],
              ),
            ),
          ),
        );
      },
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
        color: RideLinkTheme.cardDark,
        borderRadius: BorderRadius.circular(18),
        boxShadow: RideLinkTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: RideLinkTheme.accentSoft,
                child: Text(
                  step,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: RideLinkTheme.accentAmber,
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
              color: RideLinkTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          action,
        ],
      ),
    );
  }
}
