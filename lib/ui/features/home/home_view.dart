import 'package:flutter/material.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/garage_repository.dart';
import '../../../data/services/network_resilience_service.dart';
import '../../../domain/models/garage_item.dart';
import '../../../domain/models/ride_group.dart';
import '../../../domain/models/rider_profile.dart';
import '../../../services/audio_router_service.dart';
import '../../core/alongside_logo.dart';
import '../../core/alongside_widgets.dart';
import '../../core/theme.dart';
import 'missing_permissions_banner.dart';
import '../rides/create_ride_sheet.dart';
import 'trips_list_sheet.dart';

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
    this.onToggleTheme,
    this.onCreateRide,
    this.onCreateRideResult,
    this.onShareInvite,
    this.onFuelAlert,
    this.onPitStop,
    this.activeGroup,
    this.memberCount = 0,
    this.useDemo = false,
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
  final VoidCallback? onToggleTheme;
  final VoidCallback? onCreateRide;
  final Future<void> Function(CreateRideResult result)? onCreateRideResult;
  final VoidCallback? onShareInvite;
  final VoidCallback? onFuelAlert;
  final VoidCallback? onPitStop;
  final RideGroup? activeGroup;
  final int memberCount;
  final bool useDemo;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final GarageRepository _garageRepo =
      widget.useDemo ? DemoGarageRepository() : EncryptedGarageRepository();

  Future<void> _saveTripAndCreateRoom(CreateRideResult res) async {
    final meet = [
      if (res.startPoint.trim().isNotEmpty) res.startPoint.trim(),
      if (res.destination.trim().isNotEmpty) '→ ${res.destination.trim()}',
    ].join(' ');
    _garageRepo.saveScheduledRide(
      ScheduledRide(
        id: res.existingId ?? 'trip_${DateTime.now().millisecondsSinceEpoch}',
        title: res.groupName,
        startTime: res.startTime ?? DateTime.now().add(const Duration(days: 1)),
        meetPoint: meet.isEmpty ? 'Location TBD' : meet,
        rsvpCount: 1,
        isGoing: true,
      ),
    );
    if (res.existingId == null && widget.onCreateRideResult != null) {
      await widget.onCreateRideResult!(res);
    }
  }

  void _openTripsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TripsListSheet(
        garageRepo: _garageRepo,
        useDemo: widget.useDemo,
        onCreateOrSaveTrip: _saveTripAndCreateRoom,
      ),
    );
  }

  void _openCreateTrip(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CreateRideSheet(
        onCreateRide: _saveTripAndCreateRoom,
      ),
    );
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
        final isOffline =
            widget.networkService.signalQuality == SignalQuality.offline;
        final upcoming = _garageRepo.scheduledRides.firstOrNull;
        final headset = widget.audioRouter.savedHeadset;
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final surface = theme.colorScheme.surface;
        final onSurface = theme.colorScheme.onSurface;
        final borderColor =
            isDark ? AlongsideTheme.hairlineDark : AlongsideTheme.hairlineLight;
        final iconTileBg =
            isDark ? AlongsideTheme.midnightElevated : AlongsideTheme.warmIvory;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                // Top Header: Alongside Logo + Theme Toggle + Bell + Top-Right Profile Avatar
                Row(
                  children: [
                    const Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AlongsideLogo(size: 42),
                      ),
                    ),
                    if (widget.onToggleTheme != null)
                      IconButton(
                        tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                        onPressed: widget.onToggleTheme,
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          color: onSurface,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Safety & Alerts',
                      onPressed: widget.onOpenSafety,
                      icon: Icon(
                        Icons.notifications_none_rounded,
                        color: onSurface,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Semantics(
                      button: true,
                      label: 'Open rider profile',
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: widget.onOpenProfile,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AlongsideTheme.brandOrange,
                                  width: 1.6,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 17,
                                backgroundColor: iconTileBg,
                                child: Icon(
                                  Icons.person_rounded,
                                  size: 20,
                                  color: onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (isOffline) ...[
                  const AlongsideOfflineBanner(),
                  const SizedBox(height: 12),
                ],

                const MissingPermissionsBanner(),

                // Crew / Active Ride Banner Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/images/weekend_crew.png',
                          width: 46,
                          height: 46,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 46,
                            height: 46,
                            color: iconTileBg,
                            child: const Icon(
                              Icons.groups_rounded,
                              color: AlongsideTheme.brandOrange,
                            ),
                          ),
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
                              style: TextStyle(
                                color: onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.activeGroup != null
                                  ? '${widget.memberCount} Traveler${widget.memberCount == 1 ? '' : 's'} · Code ${widget.activeGroup!.code}'
                                  : headset != null
                                      ? 'Headset: ${headset.name}'
                                      : 'Tap + to create or join a trip group',
                              style: const TextStyle(
                                color: AlongsideTheme.slate,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filled(
                        tooltip: widget.activeGroup != null
                            ? 'Share invite code & link'
                            : 'Create trip group',
                        onPressed: widget.activeGroup != null
                            ? (widget.onShareInvite ?? widget.onOpenIntercom)
                            : () {
                                if (widget.onCreateRideResult != null) {
                                  _openCreateTrip(context);
                                } else {
                                  (widget.onCreateRide ?? widget.onOpenIntercom)();
                                }
                              },
                        style: IconButton.styleFrom(
                          backgroundColor: AlongsideTheme.brandOrange,
                          foregroundColor: AlongsideTheme.white,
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
                      'Start Trip',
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
                  childAspectRatio: 0.96,
                  children: [
                    _DarkHomeTile(
                      icon: Icons.map_rounded,
                      label: 'Live Map',
                      iconColor: onSurface,
                      onTap: widget.onOpenMap,
                    ),
                    _DarkHomeTile(
                      icon: Icons.mic_rounded,
                      label: 'Intercom',
                      iconColor: onSurface,
                      onTap: widget.onOpenIntercom,
                    ),
                    _DarkHomeTile(
                      icon: Icons.local_cafe_rounded,
                      label: 'Pit Stop',
                      iconColor: AlongsideTheme.warningAmber,
                      onTap: widget.onPitStop ?? widget.onStartRide,
                    ),
                    _DarkHomeTile(
                      icon: Icons.local_gas_station_rounded,
                      label: 'Fuel Alert',
                      iconColor: AlongsideTheme.brandOrange,
                      onTap: widget.onFuelAlert ?? widget.onStartRide,
                    ),
                    _DarkHomeTile(
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Split Expenses',
                      iconColor: AlongsideTheme.successGreen,
                      onTap: widget.onOpenExpenses,
                    ),
                    _DarkHomeTile(
                      icon: Icons.shield_rounded,
                      label: 'Safety',
                      iconColor: AlongsideTheme.emergencyRed,
                      onTap: widget.onOpenSafety,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Upcoming Trips Section
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Upcoming Trip',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: onSurface,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openTripsSheet(context),
                      child: Text(
                        _garageRepo.scheduledRides.isEmpty
                            ? 'Plan trip'
                            : 'See all (${_garageRepo.scheduledRides.length})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AlongsideTheme.brandOrange,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (upcoming != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            'assets/images/nandi_hills.png',
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 48,
                              height: 48,
                              color: iconTileBg,
                              child: const Icon(
                                Icons.landscape_rounded,
                                color: AlongsideTheme.brandOrange,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.useDemo
                                    ? 'Sample: ${upcoming.title}'
                                    : upcoming.title,
                                style: TextStyle(
                                  color: onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.useDemo
                                    ? 'Demo preview · ${upcoming.meetPoint}'
                                    : '${upcoming.meetPoint} · ${upcoming.rsvpCount} going',
                                style: const TextStyle(
                                  color: AlongsideTheme.slate,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => _garageRepo.toggleRsvp(upcoming.id),
                          child: Text(
                            widget.useDemo
                                ? (upcoming.isGoing ? 'Demo RSVP' : 'Sample')
                                : (upcoming.isGoing ? 'Joined' : 'RSVP'),
                            style: const TextStyle(
                              color: AlongsideTheme.brandOrange,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_note_rounded,
                          color: AlongsideTheme.slate,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No upcoming trips scheduled',
                                style: TextStyle(
                                  color: onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Create a trip or join an active group with a 6-character code.',
                                style: TextStyle(
                                  color: AlongsideTheme.slate,
                                  fontSize: 12,
                                ),
                              ),
                            ],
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
    this.iconColor = AlongsideTheme.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surface = theme.colorScheme.surface;
    final onSurface = theme.colorScheme.onSurface;
    final borderColor =
        isDark ? AlongsideTheme.hairlineDark : AlongsideTheme.hairlineLight;
    final iconBg =
        isDark ? AlongsideTheme.midnightElevated : AlongsideTheme.warmIvory;

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: iconBg,
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: onSurface,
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
