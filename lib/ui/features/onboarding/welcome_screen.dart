import 'package:flutter/material.dart';
import '../../core/ridelink_logo.dart';
import '../../core/theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    required this.onSignIn,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onSignIn;

  static const _benefits = [
    (
      icon: Icons.headset_mic_rounded,
      title: 'Universal Intercom',
      subtitle: 'One voice room across Cardo, Sena, EJEAS, BluArmor & earbuds',
    ),
    (
      icon: Icons.map_rounded,
      title: 'Live Group GPS',
      subtitle: 'Track your pack, lead & sweep positions, and offline maps',
    ),
    (
      icon: Icons.local_gas_station_rounded,
      title: 'Smart Ride Alerts',
      subtitle: 'One-tap Fuel Stop, Pit Stop, and All Good voice announcements',
    ),
    (
      icon: Icons.account_balance_wallet_rounded,
      title: 'Split Expenses',
      subtitle: 'Ride fair, share easy with simplified trip settlements',
    ),
    (
      icon: Icons.shield_rounded,
      title: 'Safety First',
      subtitle: 'Crash detection, Hold-to-SOS, 112 dial & SMS fallback',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideLinkTheme.midnight,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/welcome_hero.png',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCC111214),
                  Color(0xE6111214),
                  Color(0xFA111214),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const RideLinkLogo(size: 52),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RideLink',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: RideLinkTheme.white,
                          letterSpacing: -0.7,
                        ),
                      ),
                      Text(
                        'One ride. One voice. One connected crew.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Expanded(
                child: ListView.separated(
                  itemCount: _benefits.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, idx) {
                    final b = _benefits[idx];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RideLinkTheme.midnightSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: RideLinkTheme.hairlineDark),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor:
                                RideLinkTheme.brandOrange.withValues(alpha: 0.16),
                            child: Icon(
                              b.icon,
                              size: 20,
                              color: RideLinkTheme.brandOrange,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: RideLinkTheme.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  b.subtitle,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: onGetStarted,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Get Started'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: onSignIn,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RideLinkTheme.white,
                    side: const BorderSide(color: RideLinkTheme.hairlineDark),
                  ),
                  child: const Text('Sign In'),
                ),
              ),
            ],
          ),
        ),
      ),
        ],
      ),
    );
  }
}
