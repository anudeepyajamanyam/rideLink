import 'package:flutter/material.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/garage_repository.dart';
import '../../../data/services/network_resilience_service.dart';
import '../../../domain/models/emergency_card.dart';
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
    required this.onOpenProfile,
    required this.onOpenSafety,
    this.onCreateRide,
    this.activeGroup,
  });

  final RiderProfile riderProfile;
  final AudioRouterService audioRouter;
  final NetworkResilienceService networkService;
  final EmergencyCardRepository emergencyCardRepository;
  final VoidCallback onStartRide;
  final VoidCallback onOpenIntercom;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSafety;
  final VoidCallback? onCreateRide;
  final RideGroup? activeGroup;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final _garageRepo = DemoGarageRepository();
  EmergencyCard? _emergencyCard;

  @override
  void initState() {
    super.initState();
    _loadCard();
  }

  Future<void> _loadCard() async {
    final c = await widget.emergencyCardRepository.loadCard();
    if (mounted) setState(() => _emergencyCard = c);
  }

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
        final headset = widget.audioRouter.savedHeadset;
        final isOffline =
            widget.networkService.signalQuality == SignalQuality.offline;
        final contactsCount = _emergencyCard?.contacts.length ?? 0;
        final expiringDocs =
            _garageRepo.documents.where((d) => d.isExpiringSoon()).length;
        final upcoming = _garageRepo.scheduledRides.firstOrNull;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                // Greeting + Avatar + Safety Entry
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hello, ${widget.riderProfile.name}',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.riderProfile.fullBikeName,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Safety Centre & SOS',
                      onPressed: widget.onOpenSafety,
                      style: IconButton.styleFrom(
                        backgroundColor:
                            RideLinkTheme.emergencyRed.withValues(alpha: 0.14),
                        foregroundColor: RideLinkTheme.emergencyRed,
                      ),
                      icon: const Icon(Icons.shield_rounded),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: widget.onOpenProfile,
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: RideLinkTheme.brandOrange,
                        child: Text(
                          widget.riderProfile.name.isNotEmpty
                              ? widget.riderProfile.name[0].toUpperCase()
                              : 'R',
                          style: const TextStyle(
                            color: RideLinkTheme.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (isOffline) ...[
                  const RideLinkOfflineBanner(),
                  const SizedBox(height: 14),
                ],

                // Main Hero: Active Group or Start Ride CTA
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: RideLinkTheme.midnight,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          RideLinkStatusPill(
                            label: widget.activeGroup != null
                                ? 'Room ${widget.activeGroup!.code} Active'
                                : 'Ready for Ride',
                            icon: Icons.two_wheeler_rounded,
                            tone: widget.activeGroup != null
                                ? RideLinkStatusTone.success
                                : RideLinkStatusTone.brand,
                          ),
                          const Spacer(),
                          Text(
                            headset != null ? headset.name : 'Phone Audio',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.activeGroup?.name ?? 'Launch Riding Cockpit',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: RideLinkTheme.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Full-screen live GPS map, hands-free VOX intercom, and one-tap fuel & pit alerts.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton.icon(
                          onPressed: widget.onStartRide,
                          icon: const Icon(Icons.navigation_rounded),
                          label: const Text('Start Ride'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Quick Actions Row (Create / Intercom / Live Map / Safety)
                Row(
                  children: [
                    if (widget.onCreateRide != null) ...[
                      Expanded(
                        child: _QuickActionCard(
                          icon: Icons.add_circle_outline_rounded,
                          label: 'Create Ride',
                          accent: RideLinkTheme.brandOrange,
                          onTap: widget.onCreateRide!,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.mic_rounded,
                        label: 'Intercom',
                        onTap: widget.onOpenIntercom,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.map_rounded,
                        label: 'Live Map',
                        onTap: widget.onOpenMap,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.sos_rounded,
                        label: 'Safety',
                        accent: RideLinkTheme.emergencyRed,
                        onTap: widget.onOpenSafety,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Ride Readiness Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ride Readiness',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _ReadinessRow(
                          icon: Icons.headphones_rounded,
                          title: 'Helmet Headset',
                          status: headset != null
                              ? '${headset.name} saved'
                              : 'Not paired (Speaker fallback)',
                          ok: headset != null,
                          onTap: widget.onOpenIntercom,
                        ),
                        const Divider(height: 18),
                        _ReadinessRow(
                          icon: Icons.medical_services_rounded,
                          title: 'Emergency Contacts',
                          status: contactsCount > 0
                              ? '$contactsCount contact(s) ready'
                              : 'Add an emergency contact',
                          ok: contactsCount > 0,
                          onTap: widget.onOpenProfile,
                        ),
                        const Divider(height: 18),
                        _ReadinessRow(
                          icon: Icons.description_rounded,
                          title: 'Bike Documents',
                          status: expiringDocs > 0
                              ? '$expiringDocs document expiring soon'
                              : 'All documents valid',
                          ok: expiringDocs == 0,
                          onTap: widget.onOpenProfile,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Upcoming Ride Card
                if (upcoming != null)
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: CircleAvatar(
                        backgroundColor: RideLinkTheme.accentSoft,
                        child: const Icon(
                          Icons.event_available_rounded,
                          color: RideLinkTheme.brandOrange,
                        ),
                      ),
                      title: Text(
                        upcoming.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${upcoming.rsvpCount} riders going · ${upcoming.meetPoint}',
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () => _garageRepo.toggleRsvp(upcoming.id),
                        child: Text(upcoming.isGoing ? 'Joined' : 'RSVP'),
                      ),
                    ),
                  )
                else
                  RideLinkStateBox(
                    icon: Icons.event_note_rounded,
                    title: 'No upcoming rides scheduled',
                    subtitle:
                        'Create a voice room in Intercom or plan a route on the Map.',
                    actionLabel: 'Open Intercom',
                    onAction: widget.onOpenIntercom,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = RideLinkTheme.deepNavy,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: accent, size: 24),
              const SizedBox(height: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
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

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({
    required this.icon,
    required this.title,
    required this.status,
    required this.ok,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String status;
  final bool ok;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: ok ? RideLinkTheme.successGreen : RideLinkTheme.warningAmber,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  status,
                  style: const TextStyle(
                    fontSize: 12,
                    color: RideLinkTheme.slate,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: RideLinkTheme.slate),
        ],
      ),
    );
  }
}
