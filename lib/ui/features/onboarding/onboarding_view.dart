import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme.dart';

/// 3-screen DPDP-aligned onboarding explaining & requesting permissions
/// with clear reasons before entering the app.
class OnboardingView extends StatefulWidget {
  const OnboardingView({
    super.key,
    required this.onComplete,
    this.requestPermissionsOverride,
  });

  final VoidCallback onComplete;
  final Future<bool> Function()? requestPermissionsOverride;

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  final _controller = PageController();
  int _page = 0;
  bool _requesting = false;
  String? _permissionNotice;

  final Map<String, bool> _granted = {
    'location': false,
    'mic': false,
    'bluetooth': false,
    'notifications': false,
  };

  static const _introPages = [
    (
      icon: Icons.headset_mic_rounded,
      title: 'Any intercom, one channel',
      body:
          'Pair your Cardo, Sena, EJEAS, BluArmor, or earbuds to your phone. Alongside bridges everyone into one voice room — even in weak signal.',
    ),
    (
      icon: Icons.shield_outlined,
      title: 'Safety that respects your privacy',
      body:
          'Location is shared only inside active rides and never stored in public profiles. Crash detection, 112 dial, and SOS SMS keep you covered.',
    ),
  ];

  static const _permissionItems = [
    (
      key: 'location',
      icon: Icons.location_on_rounded,
      title: 'Location (GPS)',
      why: 'Shows your live position to your pack, finds nearby fuel/pit stops, and attaches GPS coordinates to SOS.',
    ),
    (
      key: 'mic',
      icon: Icons.mic_rounded,
      title: 'Microphone',
      why: 'Enables hands-free Open Mic (VOX) and Push-to-Talk voice communication with your group.',
    ),
    (
      key: 'bluetooth',
      icon: Icons.bluetooth_audio_rounded,
      title: 'Bluetooth & Nearby Devices',
      why: 'Detects your helmet intercom and routes voice + TTS announcements directly to your headset.',
    ),
    (
      key: 'notifications',
      icon: Icons.notifications_active_rounded,
      title: 'Notifications & Background',
      why: 'Keeps voice and GPS active when your phone screen is locked in your pocket and delivers pack alerts.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _requestSinglePermission(String key) async {
    if (widget.requestPermissionsOverride != null) {
      final ok = await widget.requestPermissionsOverride!();
      if (!mounted) return;
      setState(() => _granted[key] = ok);
      return;
    }
    setState(() {
      _requesting = true;
      _permissionNotice = null;
    });

    try {
      bool granted = false;
      switch (key) {
        case 'location':
          final status = await Permission.locationWhenInUse.request();
          granted = status.isGranted;
        case 'mic':
          final status = await Permission.microphone.request();
          granted = status.isGranted;
        case 'bluetooth':
          final statuses = await [
            Permission.bluetoothConnect,
            Permission.bluetoothScan,
          ].request();
          granted = (statuses[Permission.bluetoothConnect]?.isGranted ?? false) &&
              (statuses[Permission.bluetoothScan]?.isGranted ?? false);
        case 'notifications':
          final status = await Permission.notification.request();
          granted = status.isGranted;
      }

      if (!mounted) return;
      setState(() {
        _granted[key] = granted;
        _requesting = false;
        if (!granted) {
          _permissionNotice =
              'Permission denied. Features that need it will stay unavailable until you grant it.';
        }
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _requesting = false;
        _permissionNotice = 'Permission prompt is unavailable on this device.';
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _requesting = false;
        _permissionNotice = 'Could not request permission. You can continue without it.';
      });
    }
  }

  void _continueFromPermissions() {
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final totalPages = _introPages.length + 1;
    final isPermissionsPage = _page == totalPages - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: isPermissionsPage
                    ? const SizedBox(height: 36)
                    : TextButton(
                        onPressed: () {
                          _controller.animateToPage(
                            totalPages - 1,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: const Text('Skip to Permissions'),
                      ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemCount: totalPages,
                  itemBuilder: (_, idx) {
                    if (idx < _introPages.length) {
                      final p = _introPages[idx];
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 92,
                            height: 92,
                            decoration: const BoxDecoration(
                              color: AlongsideTheme.accentSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              p.icon,
                              size: 44,
                              color: AlongsideTheme.accentAmber,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            p.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            p.body,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      );
                    }

                    // Page 3: Interactive Permissions + Why Required
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Plain-language permissions',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Toggle each permission individually. Skipped features stay gated until enabled.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 14),
                          ..._permissionItems.map((item) {
                            final ok = _granted[item.key] ?? false;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: SwitchListTile.adaptive(
                                value: ok,
                                activeTrackColor: AlongsideTheme.brandOrange,
                                secondary: CircleAvatar(
                                  backgroundColor: ok
                                      ? AlongsideTheme.accentGreen
                                          .withValues(alpha: 0.15)
                                      : AlongsideTheme.accentSoft,
                                  child: Icon(
                                    ok ? Icons.check_rounded : item.icon,
                                    color: ok
                                        ? AlongsideTheme.accentGreen
                                        : AlongsideTheme.accentAmber,
                                  ),
                                ),
                                title: Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    item.why,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                onChanged: _requesting
                                    ? null
                                    : (_) => _requestSinglePermission(item.key),
                              ),
                            );
                          }),
                          if (_permissionNotice != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _permissionNotice!,
                              style: const TextStyle(
                                color: AlongsideTheme.accentRed,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  totalPages,
                  (i) => Container(
                    width: i == _page ? 22 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i == _page
                          ? AlongsideTheme.accentAmber
                          : AlongsideTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 58,
                child: FilledButton(
                  onPressed: _requesting
                      ? null
                      : () {
                          if (_page < totalPages - 1) {
                            _controller.nextPage(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                            );
                          } else {
                            _continueFromPermissions();
                          }
                        },
                  child: Text(
                    _requesting
                        ? 'Requesting Permission...'
                        : 'Continue',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              if (isPermissionsPage) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _requesting ? null : _continueFromPermissions,
                  child: const Text('Continue without permissions'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
