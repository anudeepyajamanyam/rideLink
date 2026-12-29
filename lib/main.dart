import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/config/app_config.dart';
import 'data/repositories/api_ride_repository.dart';
import 'data/repositories/ride_repository.dart';
import 'data/services/poi_service.dart';
import 'data/services/background_ride_service.dart';
import 'data/services/bluetooth_audio_service.dart';
import 'data/services/check_in_service.dart';
import 'data/services/deep_link_service.dart';
import 'data/services/emergency_card_repository.dart';
import 'data/services/location_service.dart';
import 'data/services/location_transport.dart';
import 'data/services/network_resilience_service.dart';
import 'data/services/sos_service.dart';
import 'data/services/trip_share_service.dart';
import 'data/services/turn_credential_client.dart';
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
import 'ui/features/auth/auth_screen.dart';
import 'ui/features/expenses/view_models/expenses_view_model.dart';
import 'ui/features/expenses/views/expenses_view.dart';
import 'ui/features/home/home_view.dart';
import 'ui/features/intercom/view_models/intercom_view_model.dart';
import 'ui/features/intercom/views/intercom_view.dart';
import 'ui/features/intercom/views/ride_mode_overlay.dart';
import 'ui/features/onboarding/onboarding_view.dart';
import 'ui/features/onboarding/rider_setup_screen.dart';
import 'ui/features/onboarding/splash_reveal_screen.dart';
import 'ui/features/onboarding/welcome_screen.dart';
import 'ui/features/profile/profile_view.dart';
import 'ui/features/rides/create_ride_sheet.dart';
import 'ui/features/safety/safety_centre_sheet.dart';
import 'ui/features/tracking/view_models/tracking_view_model.dart';
import 'ui/features/tracking/views/tracking_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.fromEnvironment();

  final serverReady = !config.useDemo && config.hasApiBaseUrl;
  final authService = AppRiderAuthService(
    apiBaseUrl: serverReady ? config.apiBaseUrl : '',
  );
  await authService.initialize();

  final RideRepository rideRepository = serverReady
      ? ApiRideRepository(
          apiBaseUrl: config.apiBaseUrl,
          getAccessToken: () => authService.account.accessToken,
          getUserId: () => authService.account.uid,
          onUnauthorized: () {
            authService.signOut();
          },
        )
      : LocalRideRepository();

  final WebSocketLocationTransport? sharedWsTransport =
      (serverReady && config.hasLocationWs)
          ? WebSocketLocationTransport(
              wsBaseUrl: config.locationWsUrl,
              getAccessToken: () => authService.account.accessToken,
            )
          : null;

  final webrtcService = WebRtcIntercomService(
    onSignalOut: sharedWsTransport?.sendSignal,
    turnServerUrl: config.turnServerUrl,
    turnCredentialClient: config.hasTokenWorker
        ? TurnCredentialClient(
            tokenWorkerBaseUrl: config.tokenWorkerBaseUrl,
            getAccessToken: () => authService.account.accessToken,
          )
        : null,
  );
  sharedWsTransport?.incomingSignals.listen((data) {
    final selfUid = authService.account.uid;
    final fromUid = data['fromUid']?.toString();
    final toUid = data['toUid']?.toString();
    if (fromUid == selfUid) return;
    if (toUid != null && toUid.isNotEmpty && toUid != selfUid) return;
    final rideId = data['rideId']?.toString() ??
        rideRepository.currentGroup?.id ??
        '';
    if (rideId.isEmpty) return;
    webrtcService.handleSignal(rideId, selfUid, data);
  });

  bool showOnboarding = true;
  ThemeMode initialThemeMode = ThemeMode.dark;
  try {
    final prefs = await SharedPreferences.getInstance();
    showOnboarding = !(prefs.getBool('alongside_onboarded_v1') ?? false);
    final savedTheme = prefs.getString('alongside_theme_mode_v1');
    initialThemeMode = switch (savedTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  } catch (_) {}

  runApp(
    AlongsideApp(
      config: config,
      serverReady: serverReady,
      authService: authService,
      rideRepository: rideRepository,
      webrtcService: webrtcService,
      locationTransport: sharedWsTransport,
      showOnboarding: showOnboarding,
      showSplash: true,
      initialThemeMode: initialThemeMode,
    ),
  );
}

class AlongsideApp extends StatefulWidget {
  const AlongsideApp({
    super.key,
    required this.rideRepository,
    required this.webrtcService,
    this.locationTransport,
    this.config,
    this.serverReady = false,
    this.authService,
    this.showOnboarding = false,
    this.showSplash = false,
    this.initialThemeMode = ThemeMode.light,
  });

  final AppConfig? config;
  final bool serverReady;
  final RiderAuthService? authService;
  final RideRepository rideRepository;
  final WebRtcIntercomService webrtcService;
  final LocationTransport? locationTransport;
  final bool showOnboarding;
  final bool showSplash;
  final ThemeMode initialThemeMode;

  @override
  State<AlongsideApp> createState() => _AlongsideAppState();
}

enum _AppEntryStage { splash, welcome, onboarding, auth, riderSetup, shell }

class _AlongsideAppState extends State<AlongsideApp> {
  late ThemeMode _themeMode = widget.initialThemeMode;
  late _AppEntryStage _stage = widget.showSplash
      ? _AppEntryStage.splash
      : (widget.showOnboarding
          ? _AppEntryStage.welcome
          : _AppEntryStage.shell);
  bool _authSignUpMode = false;
  late final RiderAuthService _authService = widget.authService ??
      (AppRiderAuthService(
        apiBaseUrl: widget.serverReady
            ? (widget.config?.apiBaseUrl ?? '')
            : '',
      )..initialize());

  Future<void> _completeOnboarding() async {
    setState(() => _stage = _AppEntryStage.auth);
  }

  Future<void> _enterRiderSetup() async {
    setState(() => _stage = _AppEntryStage.riderSetup);
  }

  Future<void> _enterShell([RiderProfile? profile]) async {
    if (profile != null) {
      await RiderProfileRepository().save(profile);
    }
    if (!mounted) return;
    setState(() => _stage = _AppEntryStage.shell);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('alongside_onboarded_v1', true);
    } catch (_) {}
  }

  @override
  void dispose() {
    if (widget.authService == null) {
      _authService.dispose();
    }
    super.dispose();
  }

  void _cycleThemeMode() {
    setState(() {
      _themeMode = switch (_themeMode) {
        ThemeMode.light => ThemeMode.dark,
        ThemeMode.dark => ThemeMode.system,
        ThemeMode.system => ThemeMode.light,
      };
    });
    final name = _themeMode.name;
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setString('alongside_theme_mode_v1', name))
        .catchError((_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final homeWidget = switch (_stage) {
      _AppEntryStage.splash => SplashRevealScreen(
          onFinished: () => setState(() {
            _stage = widget.showOnboarding
                ? _AppEntryStage.welcome
                : _AppEntryStage.shell;
          }),
        ),
      _AppEntryStage.welcome => Theme(
          data: AlongsideTheme.darkTheme,
          child: WelcomeScreen(
            onGetStarted: () => setState(() {
              _authSignUpMode = true;
              _stage = _AppEntryStage.onboarding;
            }),
            onSignIn: () => setState(() {
              _authSignUpMode = false;
              _stage = _AppEntryStage.auth;
            }),
          ),
        ),
      _AppEntryStage.onboarding => Theme(
          data: AlongsideTheme.darkTheme,
          child: OnboardingView(
            onComplete: _completeOnboarding,
          ),
        ),
      _AppEntryStage.auth => Theme(
          data: AlongsideTheme.darkTheme,
          child: AuthScreen(
            authService: _authService,
            initialSignUp: _authSignUpMode,
            onAuthenticated: _enterRiderSetup,
            onContinueAsGuest: _enterRiderSetup,
          ),
        ),
      _AppEntryStage.riderSetup => Theme(
          data: AlongsideTheme.darkTheme,
          child: RiderSetupScreen(
            initialProfile: RiderProfile(
              name: _authService.account.displayName,
            ),
            emergencyCardRepository: LocalEmergencyCardRepository(),
            onComplete: _enterShell,
          ),
        ),
      _AppEntryStage.shell => AlongsideShell(
          config: widget.config ?? AppConfig.fromEnvironment(),
          serverReady: widget.serverReady,
          rideRepository: widget.rideRepository,
          webrtcService: widget.webrtcService,
          locationTransport: widget.locationTransport,
          authService: _authService,
          onToggleTheme: _cycleThemeMode,
        ),
    };

    return MaterialApp(
      title: 'Alongside',
      debugShowCheckedModeBanner: false,
      theme: AlongsideTheme.lightTheme,
      darkTheme: AlongsideTheme.darkTheme,
      themeMode: _themeMode,
      home: homeWidget,
    );
  }
}

class AlongsideShell extends StatefulWidget {
  const AlongsideShell({
    super.key,
    required this.rideRepository,
    required this.webrtcService,
    this.locationTransport,
    this.config,
    this.serverReady = false,
    this.authService,
    this.onToggleTheme,
  });

  final AppConfig? config;
  final bool serverReady;
  final RideRepository rideRepository;
  final WebRtcIntercomService webrtcService;
  final LocationTransport? locationTransport;
  final RiderAuthService? authService;
  final VoidCallback? onToggleTheme;

  @override
  State<AlongsideShell> createState() => _AlongsideShellState();
}

class _AlongsideShellState extends State<AlongsideShell> {
  int _selectedIndex = 0;
  bool _isRideMode = false;
  bool _isCockpitOpen = false;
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
  late final CheckInService _checkInService;
  StreamSubscription<String>? _deepLinkSub;

  @override
  void initState() {
    super.initState();
    final cfg = widget.config ?? AppConfig.fromEnvironment();
    _networkService = NetworkResilienceService();
    _emergencyCardRepo = cfg.useDemo
        ? InMemoryEmergencyCardRepository()
        : EncryptedEmergencyCardRepository();
    _deepLinkService = AppLinksDeepLinkService(
      inviteBaseUrl: cfg.hasApiBaseUrl
          ? cfg.apiBaseUrl
          : 'https://alongside-api-6n6b.onrender.com',
    );

    _intercomVm = IntercomViewModel(
      rideRepository: widget.rideRepository,
      bluetoothService: BluetoothAudioService(),
      webrtcService: widget.webrtcService,
      networkService: _networkService,
      deepLinkService: _deepLinkService,
    );
    final LocationTransport? locationTransport = widget.locationTransport ??
        (cfg.hasLocationWs
            ? WebSocketLocationTransport(
                wsBaseUrl: cfg.locationWsUrl,
                getAccessToken: () => _authService.account.accessToken,
              )
            : null);

    final sosService = cfg.useDemo
        ? DemoSosService()
        : AndroidSosService(
            allowNativeSms: cfg.allowNativeSms,
            apiBaseUrl: widget.serverReady ? cfg.apiBaseUrl : '',
            getAccessToken: () => _authService.account.accessToken,
          );

    _trackingVm = TrackingViewModel(
      rideRepository: widget.rideRepository,
      locationService: LocationService(),
      sosService: sosService,
      emergencyCardRepository: _emergencyCardRepo,
      backgroundRideService: AndroidBackgroundRideService(),
      locationTransport: locationTransport,
      poiService: cfg.hasApiBaseUrl
          ? CachedOverpassPoiService(cacheBaseUrl: cfg.apiBaseUrl)
          : null,
      openRouteServiceApiKey: cfg.openRouteServiceApiKey,
      allowNativeSms: cfg.allowNativeSms,
      enableSilentSosAudio: cfg.enableSilentSosAudio,
    );
    _checkInService = CheckInService(
      sosService: sosService,
      notifications: FlutterLocalNotificationsPlugin(),
      onEscalateSos: ({bool silent = true}) =>
          _trackingVm.triggerSos(silent: silent, source: 'check-in'),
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
    _authService = widget.authService ??
        (AppRiderAuthService(
          apiBaseUrl: widget.serverReady ? cfg.apiBaseUrl : '',
        )..initialize());

    _deepLinkSub = _deepLinkService.incomingRoomCodes.listen((code) {
      _intercomVm.joinRideByCode(
        code: code,
        riderName: _riderProfile.name,
        bikeName: _riderProfile.fullBikeName,
      );
      if (mounted) setState(() => _selectedIndex = 1);
    });
    _profileRepo.load().then((p) async {
      if (mounted) setState(() => _riderProfile = p);
      final initialCode = await _deepLinkService.getInitialRoomCode();
      if (initialCode != null && mounted) {
        _intercomVm.joinRideByCode(
          code: initialCode,
          riderName: _riderProfile.name,
          bikeName: _riderProfile.fullBikeName,
        );
        setState(() => _selectedIndex = 1);
      }
    });
    _emergencyCardRepo.loadCard().then((card) {
      _checkInService.restorePersistedState(
        riderName: _riderProfile.name,
        lat: _trackingVm.centerPoint.latitude,
        lng: _trackingVm.centerPoint.longitude,
        card: card,
      );
    });
  }

  @override
  void dispose() {
    _deepLinkSub?.cancel();
    if (widget.authService == null) {
      _authService.dispose();
    }
    _checkInService.dispose();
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

    if (_isCockpitOpen) {
      return ListenableBuilder(
        listenable: _trackingVm,
        builder: (context, _) => RiderCockpitScreen(
          roomSync: _roomSyncService,
          overpassService: _overpassPitstopService,
          onCreateOrJoinRoom: () => setState(() {
            _isCockpitOpen = false;
            _selectedIndex = 1;
          }),
          onExitCockpit: () => setState(() => _isCockpitOpen = false),
          onTriggerSos: ({bool silent = false, String source = 'cockpit'}) =>
              _trackingVm.triggerSos(silent: silent, source: source),
          isCrashDetectionActive: _trackingVm.isCrashDetectionActive,
          onCrashDetectionChanged: _trackingVm.setCrashDetectionEnabled,
        ),
      );
    }

    final pages = [
      ListenableBuilder(
        key: const ValueKey(0),
        listenable: _intercomVm,
        builder: (context, _) => HomeView(
          riderProfile: _riderProfile,
          audioRouter: _audioRouterService,
          networkService: _networkService,
          emergencyCardRepository: _emergencyCardRepo,
          activeGroup: _intercomVm.group,
          memberCount: _intercomVm.members.length,
          useDemo: widget.config?.useDemo ?? false,
          onShareInvite: _intercomVm.shareCurrentAlongside,
          onStartRide: () {
            if (!_trackingVm.isTrackingLive) {
              _trackingVm.toggleLiveGps();
            }
            setState(() => _isCockpitOpen = true);
          },
          onOpenIntercom: () => setState(() => _selectedIndex = 1),
          onOpenMap: () => setState(() => _selectedIndex = 2),
          onOpenExpenses: () => setState(() => _selectedIndex = 3),
          onToggleTheme: widget.onToggleTheme,
          onOpenProfile: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (ctx) => Scaffold(
              appBar: AppBar(
                title: const Text('Rider Profile'),
                backgroundColor: Theme.of(ctx).scaffoldBackgroundColor,
              ),
              body: ProfileView(
                authService: _authService,
                riderProfile: _riderProfile,
                onProfileUpdated: (p) {
                  setState(() => _riderProfile = p);
                  _profileRepo.save(p);
                },
                audioRouter: _audioRouterService,
                emergencyCardRepository: _emergencyCardRepo,
                useDemo: widget.config?.useDemo ?? false,
                onToggleTheme: widget.onToggleTheme,
              ),
            ),
          ),
        ),
        onOpenSafety: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: AlongsideTheme.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (_) => SafetyCentreSheet(
            emergencyCardRepository: _emergencyCardRepo,
            members: _intercomVm.members,
            currentLat: _roomSyncService.selfPosition?.latitude ?? 12.9716,
            currentLng: _roomSyncService.selfPosition?.longitude ?? 77.5946,
            onTriggerSos: () =>
                _trackingVm.triggerSos(silent: false, source: 'safety_centre'),
            onSilentLeave: () => setState(() => _selectedIndex = 0),
            onDeleteAllData: _authService.deleteAccountAndLocalData,
            useDemo: widget.config?.useDemo ?? false,
            allowNativeSms: widget.config?.allowNativeSms ?? false,
            enableSilentSosAudio:
                widget.config?.enableSilentSosAudio ?? false,
            checkInService: _checkInService,
            tripShareService: (widget.config?.hasTripShare ?? false)
                ? CloudflareTripShareService(
                    workerBaseUrl: widget.config!.tripShareBaseUrl,
                  )
                : null,
          ),
        ),
        onCreateRideResult: (res) => _intercomVm.createRideGroup(
          groupName: res.groupName,
          riderName: _riderProfile.name,
          bikeName: _riderProfile.fullBikeName,
        ),
        onCreateRide: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (_) => CreateRideSheet(
            onCreateRide: (res) => _intercomVm.createRideGroup(
              groupName: res.groupName,
              riderName: _riderProfile.name,
              bikeName: _riderProfile.fullBikeName,
            ),
          ),
        ),
        ),
      ),
      ListenableBuilder(
        key: const ValueKey(1),
        listenable: _trackingVm,
        builder: (context, _) => IntercomView(
          viewModel: _intercomVm,
          apiRepository: widget.rideRepository is ApiRideRepository
              ? widget.rideRepository as ApiRideRepository
              : null,
          emergencyCardRepository: _emergencyCardRepo,
          onOpenRideMode: () => setState(() => _isCockpitOpen = true),
          onTriggerSos: ({bool silent = false, String source = 'intercom'}) =>
              _trackingVm.triggerSos(silent: silent, source: source),
          isCrashDetectionActive: _trackingVm.isCrashDetectionActive,
          onCrashDetectionChanged: _trackingVm.setCrashDetectionEnabled,
          riderProfile: _riderProfile,
          onProfileUpdated: (p) {
            setState(() => _riderProfile = p);
            _profileRepo.save(p);
          },
        ),
      ),
      TrackingView(key: const ValueKey(2), viewModel: _trackingVm),
      ExpensesView(key: const ValueKey(3), viewModel: _expensesVm),
    ];

    return Scaffold(
      extendBody: false,
      body: Column(
        children: [
          if (!(widget.config?.useDemo ?? false) && !widget.serverReady)
            Material(
              color: Colors.amber.shade800,
              child: const SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_off_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Offline mode · Changes saved on this device',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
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
          ),
        ],
      ),
      bottomNavigationBar: FloatingPillNav(
        selectedIndex: _selectedIndex,
        onSelected: (idx) => setState(() => _selectedIndex = idx),
      ),
    );
  }
}
