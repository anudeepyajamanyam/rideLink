import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// 3-screen DPDP-aligned onboarding explaining permissions in plain language.
class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    (
      icon: Icons.headset_mic_rounded,
      title: 'Any intercom, one channel',
      body:
          'Pair your Cardo, Sena, BluArmor, or earbuds to your phone. RideLink bridges everyone into one voice room — even in weak signal.',
    ),
    (
      icon: Icons.shield_outlined,
      title: 'Safety that respects your privacy',
      body:
          'Location is shared only inside active rides and never stored in public profiles. Crash detection, 112 dial, and SOS SMS keep you covered.',
    ),
    (
      icon: Icons.tune_rounded,
      title: 'Plain-language permissions',
      body:
          '• Location: only while riding\n• Mic & Bluetooth: only when voice is on\n• Notifications & Battery: keeps GPS alive with screen off',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onComplete,
                  child: const Text('Skip'),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemCount: _pages.length,
                  itemBuilder: (_, idx) {
                    final p = _pages[idx];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 92,
                          height: 92,
                          decoration: const BoxDecoration(
                            color: RideLinkTheme.accentSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            p.icon,
                            size: 44,
                            color: RideLinkTheme.accentAmber,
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
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.5,
                            color: RideLinkTheme.textSecondary,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _pages.length,
                  (i) => Container(
                    width: i == _page ? 22 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i == _page
                          ? RideLinkTheme.accentAmber
                          : RideLinkTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 58, // Glove-friendly 58dp target
                child: FilledButton(
                  onPressed: () {
                    if (_page < _pages.length - 1) {
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      );
                    } else {
                      widget.onComplete();
                    }
                  },
                  child: Text(
                    _page < _pages.length - 1 ? 'Continue' : 'Start Riding',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
