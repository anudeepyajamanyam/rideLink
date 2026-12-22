import 'package:flutter/material.dart';
import '../../../data/services/bike_catalog_service.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../domain/models/emergency_card.dart';
import '../../../domain/models/rider_profile.dart';
import '../../core/theme.dart';
import '../safety/emergency_card_sheet.dart';
import 'rider_profile_sheet.dart';

/// Screen 4 in the Alongside Handoff: Rider Type, Motorcycle, and Emergency Card setup.
class RiderSetupScreen extends StatefulWidget {
  const RiderSetupScreen({
    super.key,
    required this.initialProfile,
    required this.emergencyCardRepository,
    required this.onComplete,
  });

  final RiderProfile initialProfile;
  final EmergencyCardRepository emergencyCardRepository;
  final ValueChanged<RiderProfile> onComplete;

  @override
  State<RiderSetupScreen> createState() => _RiderSetupScreenState();
}

class _RiderSetupScreenState extends State<RiderSetupScreen> {
  late RiderProfile _profile = widget.initialProfile;
  EmergencyCard _card = const EmergencyCard();

  @override
  void initState() {
    super.initState();
    _loadCard();
  }

  Future<void> _loadCard() async {
    final c = await widget.emergencyCardRepository.loadCard();
    if (mounted) setState(() => _card = c);
  }

  Future<void> _editBike() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RiderProfileSheet(
        initialProfile: _profile,
        bikeCatalogService: OpenSourceBikeCatalogService(),
        onSaved: (updated) {
          setState(() => _profile = updated);
        },
      ),
    );
  }

  Future<void> _editEmergencyCard() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => EmergencyCardSheet(
        repository: widget.emergencyCardRepository,
      ),
    );
    await _loadCard();
  }

  @override
  Widget build(BuildContext context) {
    final types = const [
      RiderType.solo,
      RiderType.pillion,
      RiderType.packLead,
      RiderType.adventure,
    ];
    final labels = const {
      RiderType.solo: 'Solo',
      RiderType.pillion: 'Pillion',
      RiderType.packLead: 'Group',
      RiderType.adventure: 'Touring',
    };
    final isPillion = _profile.riderType.isPillion;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    Center(
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 38,
                            backgroundColor: AlongsideTheme.midnightElevated,
                            child: const Icon(
                              Icons.person_rounded,
                              size: 38,
                              color: AlongsideTheme.white,
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: CircleAvatar(
                              radius: 13,
                              backgroundColor: AlongsideTheme.brandOrange,
                              child: const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: AlongsideTheme.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _profile.name,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Rider Type',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AlongsideTheme.slate,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: types.map((t) {
                        final selected = _profile.riderType == t;
                        return ChoiceChip(
                          label: Text(labels[t] ?? t.label),
                          selected: selected,
                          selectedColor: AlongsideTheme.brandOrange,
                          labelStyle: TextStyle(
                            color: selected
                                ? AlongsideTheme.white
                                : Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => setState(
                            () => _profile = _profile.copyWith(riderType: t),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isPillion ? 'Passenger Details (Optional)' : 'Motorcycle',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AlongsideTheme.slate,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        leading: Container(
                          width: 56,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AlongsideTheme.accentSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: (!isPillion && (_profile.bikeImageUrl ?? '').isNotEmpty)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    _profile.bikeImageUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.two_wheeler_rounded,
                                      color: AlongsideTheme.brandOrange,
                                    ),
                                  ),
                                )
                              : Icon(
                                  isPillion
                                      ? Icons.airline_seat_recline_normal_rounded
                                      : Icons.two_wheeler_rounded,
                                  color: AlongsideTheme.brandOrange,
                                ),
                        ),
                        title: Text(
                          isPillion ? 'Pillion / Passenger' : _profile.fullBikeName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          isPillion
                              ? 'Join a rider\'s trip room to share intercom & live safety alerts.'
                              : 'Tap Edit to select make & model',
                        ),
                        trailing: OutlinedButton(
                          onPressed: _editBike,
                          child: const Text('Edit'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(14),
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x1FE53945),
                          child: Icon(
                            Icons.medical_services_rounded,
                            color: AlongsideTheme.emergencyRed,
                          ),
                        ),
                        title: const Text(
                          'Emergency & Medical Card',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Blood Group: ${_card.bloodGroup.trim().isEmpty ? 'Not entered' : _card.bloodGroup.trim()} | ${_card.contacts.length} contact(s)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _editEmergencyCard,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () => widget.onComplete(_profile),
                  child: const Text('Next'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
