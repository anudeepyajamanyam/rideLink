import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/repositories/ride_repository.dart';
import 'data/services/background_ride_service.dart';
import 'data/services/bluetooth_audio_service.dart';
import 'data/services/deep_link_service.dart';
import 'data/services/emergency_card_repository.dart';
import 'data/services/location_service.dart';
import 'data/services/network_resilience_service.dart';
import 'data/services/sos_service.dart';
import 'data/services/webrtc_intercom_service.dart';
import 'domain/models/rider_profile.dart';
import 'services/audio_router_service.dart';
import 'services/auth_service.dart';
import 'services/overpass_pitstop_service.dart';
import 'services/room_sync_service.dart';
import 'services/voice_announcer_service.dart';
import 'ui/cockpit/rider_cockpit_screen.dart';
import 'ui/core/motion_widgets.dart';
import 'ui/core/theme.dart';
import 'ui/features/expenses/view_models/expenses_view_model.dart';
import 'ui/features/expenses/views/expenses_view.dart';
import 'ui/features/intercom/view_models/intercom_view_model.dart';
import 'ui/features/intercom/views/intercom_view.dart';
import 'ui/features/intercom/views/ride_mode_overlay.dart';
import 'ui/features/onboarding/onboarding_view.dart';
import 'ui/features/profile/profile_view.dart';
import 'ui/features/tracking/view_models/tracking_view_model.dart';
import 'ui/features/tracking/views/tracking_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = Firebase.apps.isNotEmpty;
  } catch (_) {
    firebaseReady = false;
  }

  final RideRepository rideRepository = firebaseReady
      ? FirebaseRideRepository(
          firestore: FirebaseFirestore.instance,
          auth: FirebaseAuth.instance,
        )
      : LocalRideRepository();

  final webrtcService = WebRtcIntercomService(
    firestore: firebaseReady ? FirebaseFirestore.instance : null,
  );

  bool showOnboarding = true;
  try {
    final prefs = await SharedPreferences.getInstance();
    showOnboarding = !(prefs.getBool('ridelink_onboarded_v1') ?? false);
  } catch (_) {}

  runApp(
    RideLinkApp(
      rideRepository: rideRepository,
      webrtcService: webrtcService,
      showOnboarding: showOnboarding,
    ),
  );
}

class RideLinkApp extends StatefulWidget {
  const RideLinkApp({
    super.key,
    required this.rideRepository,
    required this.webrtcService,
    this.showOnboarding = false,
  });

  final RideRepository rideRepository;
  final WebRtcIntercomService webrtcService;
  final bool showOnboarding;

  @override
  State<RideLinkApp> createState() => _RideLinkAppState();
}

class _RideLinkAppState extends State<RideLinkApp> {
  ThemeMode _themeMode = ThemeMode.light;
  late bool _showOnboarding = widget.showOnboarding;

  Future<void> _completeOnboarding() async {
    setState(() => _showOnboarding = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('ridelink_onboarded_v1', true);
    } catch (_) {}
  }

  void _cycleThemeMode() {
    setState(() {
      _themeMode = switch (_themeMode) {
        ThemeMode.light => ThemeMode.dark,
        ThemeMode.dark => ThemeMode.system,
        ThemeMode.system => ThemeMode.light,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RideLink',
      debugShowCheckedModeBanner: false,
      theme: RideLinkTheme.lightTheme,
      darkTheme: RideLinkTheme.darkTheme,
      themeMode: _themeMode,
      home: _showOnboarding
          ? OnboardingView(onComplete: _completeOnboarding)
          : RideLinkShell(
              rideRepository: widget.rideRepository,
              webrtcService: widget.webrtcService,
              onToggleTheme: _cycleThemeMode,
            ),
    );
  }
}

class RideLinkShell extends StatefulWidget {
  const RideLinkShell({
    super.key,
    required this.rideRepository,
    required this.webrtcService,
    this.onToggleTheme,
  });

  final RideRepository rideRepository;
  final WebRtcIntercomService webrtcService;
  final VoidCallback? onToggleTheme;

  @override
  State<RideLinkShell> createState() => _RideLinkShellState();
}

class _RideLinkShellState extends State<RideLinkShell> {
  int _selectedIndex = 0;
  bool _isRideMode = false;
  RiderProfile _riderProfile = const RiderProfile();
  final _profileRepo = RiderProfileRepository();

  late final NetworkResilienceService _networkService;
  late final EmergencyCardRepository _emergencyCardRepo;
  late final DeepLinkService _deepLinkService;
  late final IntercomViewModel _intercomVm;
  late final TrackingViewModel _trackingVm;
  late final ExpensesViewModel _expensesVm;
  late final AudioRouterService _audioRouterService;
  late final VoiceAnnouncerService _voiceAnnouncerService;
  late final OverpassPitstopService _overpassPitstopService;
  late final RoomSyncService _roomSyncService;
  late final RiderAuthService _authService;
  StreamSubscription<String>? _deepLinkSub;

  @override
  void initState() {
    super.initState();
    _networkService = NetworkResilienceService();
    _emergencyCardRepo = widget.rideRepository.isFirebaseBacked
        ? LocalEmergencyCardRepository()
        : InMemoryEmergencyCardRepository();
    _deepLinkService = AppLinksDeepLinkService();

    _intercomVm = IntercomViewModel(
      rideRepository: widget.rideRepository,
      bluetoothService: BluetoothAudioService(),
      webrtcService: widget.webrtcService,
      networkService: _networkService,
      deepLinkService: _deepLinkService,
    );
    _trackingVm = TrackingViewModel(
      rideRepository: widget.rideRepository,
      locationService: LocationService(),
      sosService: widget.rideRepository.isFirebaseBacked
          ? AndroidSosService()
          : DemoSosService(),
      emergencyCardRepository: _emergencyCardRepo,
      backgroundRideService: AndroidBackgroundRideService(),
    );
    _expensesVm = ExpensesViewModel(
      rideRepository: widget.rideRepository,
    );
    _audioRouterService = AudioRouterService();
    _voiceAnnouncerService = VoiceAnnouncerService();
    _overpassPitstopService = OverpassPitstopService();
    _roomSyncService = RoomSyncService(
      rideRepository: widget.rideRepository,
      webrtcService: widget.webrtcService,
      networkService: _networkService,
      locationService: LocationService(),
      audioRouter: _audioRouterService,
      voiceAnnouncer: _voiceAnnouncerService,
    );
    _authService = AppRiderAuthService(
      firebaseAuth:
          widget.rideRepository.isFirebaseBacked ? FirebaseAuth.instance : null,
    )..initialize();

    _deepLinkSub = _deepLinkService.incomingRoomCodes.listen((code) {
      _intercomVm.joinRideByCode(
        code: code,
        riderName: _riderProfile.name,
        bikeName: _riderProfile.fullBikeName,
      );
    });
    _profileRepo.load().then((p) {
      if (mounted) setState(() => _riderProfile = p);
    });
  }

  @override
  void dispose() {
    _deepLinkSub?.cancel();
    _authService.dispose();
    _roomSyncService.dispose();
    _audioRouterService.dispose();
    _intercomVm.dispose();
    _trackingVm.dispose();
    _expensesVm.dispose();
    _networkService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isRideMode) {
      final selfSpeed = _intercomVm.members
              .where((m) => m.isCurrentUser)
              .firstOrNull
              ?.speedKmh ??
          0.0;
      return RideModeOverlay(
        speedKmh: selfSpeed,
        isPttPressed: _intercomVm.isPttPressed,
        onPttDown: () => _intercomVm.setPttPressed(true),
        onPttUp: () => _intercomVm.setPttPressed(false),
        onExitRideMode: () => setState(() => _isRideMode = false),
      );
    }

    final pages = [
      IntercomView(
        key: const ValueKey(0),
        viewModel: _intercomVm,
        emergencyCardRepository: _emergencyCardRepo,
        onOpenRideMode: () => setState(() => _isRideMode = true),
        riderProfile: _riderProfile,
        onProfileUpdated: (p) {
          setState(() => _riderProfile = p);
          _profileRepo.save(p);
        },
      ),
      RiderCockpitScreen(
        key: const ValueKey(1),
        roomSync: _roomSyncService,
        overpassService: _overpassPitstopService,
        onCreateOrJoinRoom: () => setState(() => _selectedIndex = 0),
      ),
      TrackingView(key: const ValueKey(2), viewModel: _trackingVm),
      ExpensesView(key: const ValueKey(3), viewModel: _expensesVm),
      ProfileView(
        key: const ValueKey(4),
        authService: _authService,
        riderProfile: _riderProfile,
        onProfileUpdated: (p) {
          setState(() => _riderProfile = p);
          _profileRepo.save(p);
        },
        audioRouter: _audioRouterService,
        emergencyCardRepository: _emergencyCardRepo,
        onToggleTheme: widget.onToggleTheme,
      ),
    ];

    return Scaffold(
      extendBody: false,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        child: pages[_selectedIndex],
      ),
      bottomNavigationBar: FloatingPillNav(
        selectedIndex: _selectedIndex,
        onSelected: (idx) => setState(() => _selectedIndex = idx),
      ),
    );
  }
}
