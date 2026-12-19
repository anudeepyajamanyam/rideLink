import 'package:flutter/material.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/garage_repository.dart';
import '../../../data/services/network_resilience_service.dart';
import '../../../domain/models/ride_group.dart';
import '../../../domain/models/rider_profile.dart';
import '../../../services/audio_router_service.dart';
import '../../core/ridelink_widgets.dart';
import '../../core/theme.dart';

class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
    required this.riderProfile,
    required this.audioRouter,
    required this.networkService,
    required this.emergencyCardRepository,
    required this.onStartRide,
    required this.onOpenIntercom,
    required this.onOpenMap,
    required this.onOpenExpenses,
    required this.onOpenProfile,
    required this.onOpenSafety,
    this.onCreateRide,
    this.onFuelAlert,
    this.onPitStop,
    this.activeGroup,
    this.memberCount = 0,
  });

  final RiderProfile riderProfile;
  final AudioRouterService audioRouter;
  final NetworkResilienceService networkService;
  final EmergencyCardRepository emergencyCardRepository;
  final VoidCallback onStartRide;
  final VoidCallback onOpenIntercom;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenExpenses;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSafety;
  final VoidCallback? onCreateRide;
  final VoidCallback? onFuelAlert;
  final VoidCallback? onPitStop;
  final RideGroup? activeGroup;
  final int memberCount;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final _garageRepo = DemoGarageRepository();

  @override
  void dispose() {
    _garageRepo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.audioRouter,
        widget.networkService,
        _garageRepo,
      ]),
      builder: (context, _) {
        final isOffline =
            widget.networkService.signalQuality == SignalQuality.offline;
        final upcoming = _garageRepo.scheduledRides.firstOrNull;
        final headset = widget.audioRouter.savedHeadset;

        return Scaffold(
          backgroundColor: RideLinkTheme.midnight,
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                // Top Header: RideLink Logo + Bell + Top-Right Profile Avatar
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: RideLinkTheme.brandOrange,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.two_wheeler_rounded,
                        color: RideLinkTheme.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'RideLink',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: RideLinkTheme.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Safety & Alerts',
                      onPressed: widget.onOpenSafety,
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        color: RideLinkTheme.white,
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: widget.onOpenProfile,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: RideLinkTheme.brandOrange,
                            width: 1.6,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 17,
                          backgroundColor: RideLinkTheme.midnightElevated,
                          child: Text(
                            widget.riderProfile.name.isNotEmpty
                                ? widget.riderProfile.name[0].toUpperCase()
                                : 'R',
                            style: const TextStyle(
                              color: RideLinkTheme.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (isOffline) ...[
                  const RideLinkOfflineBanner(),
                  const SizedBox(height: 12),
                ],

                // Crew / Active Ride Banner Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RideLinkTheme.midnightSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: RideLinkTheme.hairlineDark),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: RideLinkTheme.midnightElevated,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.groups_rounded,
                          color: RideLinkTheme.brandOrange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.activeGroup?.name ??
                                  widget.riderProfile.fullBikeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: RideLinkTheme.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.activeGroup != null
                                  ? '${widget.memberCount} Riders · Code ${widget.activeGroup!.code}'
                                  : headset != null
                                      ? 'Headset: ${headset.name}'
                                      : 'Tap + to create or join a ride crew',
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filled(
                        onPressed: widget.onCreateRide ?? widget.onOpenIntercom,
                        style: IconButton.styleFrom(
                          backgroundColor: RideLinkTheme.brandOrange,
                          foregroundColor: RideLinkTheme.white,
                        ),
                        icon: Icon(
                          widget.activeGroup != null
                              ? Icons.ios_share_rounded
                              : Icons.add_rounded,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Primary CTA: Start Ride
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: widget.onStartRide,
                    child: const Text(
                      'Start Ride',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 2x3 Action Grid (Matches Screen 5 in Reference Image)
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    _DarkHomeTile(
                      icon: Icons.map_rounded,
                      label: 'Live Map',
                      onTap: widget.onOpenMap,
                    ),
                    _DarkHomeTile(
                      icon: Icons.mic_rounded,
                      label: 'Intercom',
                      onTap: widget.onOpenIntercom,
                    ),
                    _DarkHomeTile(
                      icon: Icons.local_cafe_rounded,
                      label: 'Pit Stop',
                      iconColor: RideLinkTheme.warningAmber,
                      onTap: widget.onPitStop ?? widget.onStartRide,
                    ),
                    _DarkHomeTile(
                      icon: Icons.local_gas_station_rounded,
                      label: 'Fuel Alert',
                      iconColor: RideLinkTheme.brandOrange,
                      onTap: widget.onFuelAlert ?? widget.onStartRide,
                    ),
                    _DarkHomeTile(
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Split Expenses',
                      iconColor: RideLinkTheme.successGreen,
                      onTap: widget.onOpenExpenses,
                    ),
                    _DarkHomeTile(
                      icon: Icons.shield_rounded,
                      label: 'Safety',
                      iconColor: RideLinkTheme.emergencyRed,
                      onTap: widget.onOpenSafety,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Upcoming Ride Section
                const Text(
                  'Upcoming Ride',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: RideLinkTheme.white,
                  ),
                ),
                const SizedBox(height: 10),
                if (upcoming != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: RideLinkTheme.midnightSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: RideLinkTheme.hairlineDark),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: RideLinkTheme.midnightElevated,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.landscape_rounded,
                            color: RideLinkTheme.brandOrange,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                upcoming.title,
                                style: const TextStyle(
                                  color: RideLinkTheme.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${upcoming.meetPoint} · ${upcoming.rsvpCount} going',
                                style: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => _garageRepo.toggleRsvp(upcoming.id),
                          child: Text(
                            upcoming.isGoing ? 'Joined' : 'View Details ›',
                            style: const TextStyle(
                              color: RideLinkTheme.brandOrange,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DarkHomeTile extends StatelessWidget {
  const _DarkHomeTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = RideLinkTheme.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RideLinkTheme.midnightSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: RideLinkTheme.hairlineDark),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: RideLinkTheme.midnightElevated,
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: RideLinkTheme.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
