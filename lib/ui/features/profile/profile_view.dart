import 'package:flutter/material.dart';
import '../../../data/services/bike_catalog_service.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/garage_repository.dart';
import '../../../domain/models/emergency_card.dart';
import '../../../domain/models/rider_profile.dart';
import '../../../services/audio_router_service.dart';
import '../../../services/auth_service.dart';
import '../../cockpit/intercom_pairing_sheet.dart';
import '../../core/theme.dart';
import '../../core/vehicle_artwork.dart';
import '../onboarding/rider_profile_sheet.dart';
import '../safety/emergency_card_sheet.dart';
import 'garage_documents_sheet.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({
    super.key,
    required this.authService,
    required this.riderProfile,
    required this.onProfileUpdated,
    required this.audioRouter,
    required this.emergencyCardRepository,
    this.onToggleTheme,
    this.useDemo = false,
    this.garageRepository,
  });

  final RiderAuthService authService;
  final RiderProfile riderProfile;
  final ValueChanged<RiderProfile> onProfileUpdated;
  final AudioRouterService audioRouter;
  final EmergencyCardRepository emergencyCardRepository;
  final VoidCallback? onToggleTheme;
  final bool useDemo;
  final GarageRepository? garageRepository;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  late final GarageRepository _garageRepo = widget.garageRepository ??
      (widget.useDemo ? DemoGarageRepository() : EncryptedGarageRepository());
  late final bool _ownsGarageRepo = widget.garageRepository == null;

  bool _isRegisterMode = false;
  bool _isSubmitting = false;
  EmergencyCard? _emergencyCard;

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = widget.riderProfile.name;
    _loadEmergencyCard();
    final repo = _garageRepo;
    if (repo is EncryptedGarageRepository) {
      repo.load();
    }
  }

  Future<void> _loadEmergencyCard() async {
    final card = await widget.emergencyCardRepository.loadCard();
    if (mounted) setState(() => _emergencyCard = card);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    if (_ownsGarageRepo) {
      _garageRepo.dispose();
    }
    super.dispose();
  }

  Future<void> _submitAuth() async {
    setState(() => _isSubmitting = true);
    final ok = _isRegisterMode
        ? await widget.authService.registerWithEmail(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
            displayName: _nameCtrl.text,
          )
        : await widget.authService.signInWithEmail(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
          );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok && widget.authService.account.displayName.isNotEmpty) {
      widget.onProfileUpdated(
        widget.riderProfile.copyWith(name: widget.authService.account.displayName),
      );
      _passwordCtrl.clear();
    }
  }

  Future<void> _openRiderProfileEditor() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AlongsideTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RiderProfileSheet(
        initialProfile: widget.riderProfile,
        bikeCatalogService: OpenSourceBikeCatalogService(),
        onSaved: (updated) => widget.onProfileUpdated(updated),
      ),
    );
  }

  Future<void> _openEmergencyCardEditor() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AlongsideTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => EmergencyCardSheet(
        repository: widget.emergencyCardRepository,
      ),
    );
    await _loadEmergencyCard();
  }

  void _openPairingWizard() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => IntercomPairingSheet(audioRouter: widget.audioRouter),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account & Local Data?'),
        content: const Text(
          'This removes your saved rider profile, emergency card, paired headset preference, and signs out of your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AlongsideTheme.accentRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.authService.deleteAccountAndLocalData();
      await widget.audioRouter.clearSavedHeadset();
      widget.onProfileUpdated(const RiderProfile());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account & local data deleted.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.authService, widget.audioRouter, _garageRepo]),
      builder: (context, _) {
        final account = widget.authService.account;
        final savedGear = widget.audioRouter.savedHeadset;
        final profile = widget.riderProfile;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rider Profile',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Account, bike garage, headset & safety info',
                            style: TextStyle(
                              fontSize: 13,
                              color: AlongsideTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onToggleTheme != null)
                      IconButton.outlined(
                        tooltip: 'Switch Light / Dark Theme',
                        onPressed: widget.onToggleTheme,
                        icon: const Icon(Icons.brightness_6_rounded),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // 1. Account & Login Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: account.isSignedIn
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AlongsideTheme.accentAmber,
                                    child: Text(
                                      account.displayName.isNotEmpty
                                          ? account.displayName[0].toUpperCase()
                                          : 'R',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18,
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
                                          account.displayName,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          account.email ?? 'Signed in',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AlongsideTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Chip(
                                    label: Text(
                                      account.isServerBacked
                                          ? 'Cloud Sync'
                                          : 'Local',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Rider ID: ${account.uid}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AlongsideTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: widget.authService.signOut,
                                    icon: const Icon(Icons.logout_rounded, size: 16),
                                    label: const Text('Sign Out'),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.login_rounded,
                                    color: AlongsideTheme.accentAmber,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _isRegisterMode
                                          ? 'Create Rider Account'
                                          : 'Sign In to Rider Account',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => setState(
                                      () => _isRegisterMode = !_isRegisterMode,
                                    ),
                                    child: Text(
                                      _isRegisterMode ? 'Have account?' : 'Sign Up',
                                    ),
                                  ),
                                ],
                              ),
                              if (_isRegisterMode) ...[
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Rider Display Name',
                                    prefixIcon: Icon(Icons.person_outline_rounded),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              TextField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  labelText: 'Email Address',
                                  prefixIcon: Icon(Icons.email_outlined),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _passwordCtrl,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Password (6+ chars)',
                                  prefixIcon: Icon(Icons.lock_outline_rounded),
                                ),
                              ),
                              if (widget.authService.lastError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  widget.authService.lastError!,
                                  style: const TextStyle(
                                    color: AlongsideTheme.accentRed,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _isSubmitting ? null : _submitAuth,
                                  icon: Icon(
                                    _isRegisterMode
                                        ? Icons.person_add_rounded
                                        : Icons.login_rounded,
                                  ),
                                  label: Text(
                                    _isSubmitting
                                        ? 'Please wait...'
                                        : _isRegisterMode
                                            ? 'Create Account'
                                            : 'Sign In',
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Rider & Motorcycle Details
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.two_wheeler_rounded,
                              color: AlongsideTheme.accentAmber,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Rider & Bike Info',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _openRiderProfileEditor,
                              icon: const Icon(Icons.edit_rounded, size: 16),
                              label: const Text('Edit'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        VehicleArtwork(
                          vehicleLabel: profile.fullBikeName,
                          isPillion: profile.riderType.isPillion,
                          height: 128,
                        ),
                        const SizedBox(height: 10),
                        _InfoRow(label: 'Rider Name', value: profile.name),
                        _InfoRow(label: 'Rider Type', value: profile.riderType.label),
                        _InfoRow(
                          label: 'Motorcycle',
                          value: profile.fullBikeName,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Intercom & Audio Gear
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.headphones_rounded,
                      color: savedGear != null
                          ? AlongsideTheme.accentGreen
                          : AlongsideTheme.accentAmber,
                    ),
                    title: Text(
                      savedGear != null
                          ? '${savedGear.name} (${savedGear.brand})'
                          : 'No Headset Saved',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Audio Route: ${widget.audioRouter.audioMode.label}',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: _openPairingWizard,
                      child: Text(savedGear != null ? 'Manage' : 'Connect'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Emergency & Medical Card
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.medical_services_rounded,
                      color: AlongsideTheme.accentRed,
                    ),
                    title: const Text(
                      'Emergency & Medical Card',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _emergencyCard != null
                          ? 'Blood: ${_emergencyCard!.bloodGroup.trim().isEmpty ? 'Not entered' : _emergencyCard!.bloodGroup.trim()} · ${_emergencyCard!.contacts.length} contact(s)'
                          : 'Tap to configure blood group & SOS contacts',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: _openEmergencyCardEditor,
                      child: const Text('Edit'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 5. Garage & Documents Summary
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.folder_shared_rounded,
                                color: AlongsideTheme.accentAmber),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Bike Documents & Service',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(24),
                                  ),
                                ),
                                builder: (_) => GarageDocumentsSheet(
                                  repository: _garageRepo,
                                ),
                              ),
                              child: const Text('Manage'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_garageRepo.documents.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'No documents saved yet. Tap Manage to add RC, Insurance, PUC, or DL.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AlongsideTheme.textSecondary,
                              ),
                            ),
                          )
                        else
                          ..._garageRepo.documents.map(
                            (doc) => _InfoRow(
                              label: doc.kind.label,
                              value: doc.isExpiringSoon()
                                  ? '${doc.referenceNumber} (Expiring soon)'
                                  : doc.referenceNumber,
                            ),
                          ),
                        const Divider(height: 18),
                        if (_garageRepo.reminders.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'No service reminders yet.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AlongsideTheme.textSecondary,
                              ),
                            ),
                          )
                        else
                          ..._garageRepo.reminders.map(
                            (rem) => CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: rem.completed,
                              onChanged: (_) => _garageRepo.toggleReminder(rem.id),
                              title: Text(rem.title),
                              subtitle: Text('Due at ${rem.dueKm} km'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 6. DPDP Privacy Deletion
                OutlinedButton.icon(
                  onPressed: _confirmDeleteAccount,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AlongsideTheme.accentRed,
                    side: const BorderSide(color: AlongsideTheme.accentRed),
                  ),
                  icon: const Icon(Icons.delete_forever_rounded),
                  label: const Text('Delete Account & All Local Data'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AlongsideTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
