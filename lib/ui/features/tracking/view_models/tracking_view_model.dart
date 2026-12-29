import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';
import '../../../../data/repositories/ride_repository.dart';
import '../../../../data/services/background_ride_service.dart';
import '../../../../data/services/emergency_card_repository.dart';
import '../../../../data/services/location_service.dart';
import '../../../../data/services/location_transport.dart';
import '../../../../data/services/offline_map_service.dart';
import '../../../../data/services/poi_service.dart';
import '../../../../data/services/routing_service.dart';
import '../../../../data/services/silent_sos_audio_service.dart';
import '../../../../data/services/sos_service.dart';
import '../../../../data/services/weather_service.dart';
import '../../../../domain/models/ride_group.dart';
import '../../../../domain/models/ride_pin.dart';
import '../../../../domain/models/ride_route.dart';
import '../../../../domain/models/rider.dart';
import '../../../../domain/use_cases/crash_detector.dart';
import '../../../../domain/use_cases/pack_monitor.dart';

class TrackingViewModel extends ChangeNotifier {
  TrackingViewModel({
    required RideRepository rideRepository,
    required LocationService locationService,
    SosService? sosService,
    EmergencyCardRepository? emergencyCardRepository,
    BackgroundRideService? backgroundRideService,
    CrashDetector? crashDetector,
    PackMonitor? packMonitor,
    RoutingService? routingService,
    OfflineMapService? offlineMapService,
    PoiService? poiService,
    WeatherService? weatherService,
    SilentSosAudioService? silentSosAudioService,
    LocationTransport? locationTransport,
    String openRouteServiceApiKey = '',
    bool allowNativeSms = false,
    this.enableSilentSosAudio = false,
  })  : _rideRepository = rideRepository,
        _locationService = locationService,
        _sosService = sosService ?? AndroidSosService(allowNativeSms: allowNativeSms),
        _emergencyCardRepository =
            emergencyCardRepository ?? EncryptedEmergencyCardRepository(),
        _backgroundRideService =
            backgroundRideService ?? AndroidBackgroundRideService(),
        _crashDetector = crashDetector ?? CrashDetector(),
        _packMonitor = packMonitor ?? PackMonitor(),
        _routingService = routingService ??
            OpenRouteServiceRouting(apiKey: openRouteServiceApiKey),
        _offlineMapService = offlineMapService ?? R2OfflineMapService(baseR2Url: ''),
        _poiService = poiService ?? CachedOverpassPoiService(cacheBaseUrl: ''),
        _weatherService = weatherService ?? OpenMeteoWeatherService(),
        _silentSosAudioService =
            silentSosAudioService ?? AndroidSilentSosAudioService(),
        _locationTransport = locationTransport {
    _init();
  }

  final RideRepository _rideRepository;
  final LocationService _locationService;
  final SosService _sosService;
  final EmergencyCardRepository _emergencyCardRepository;
  final BackgroundRideService _backgroundRideService;
  final CrashDetector _crashDetector;
  final PackMonitor _packMonitor;
  final RoutingService _routingService;
  final OfflineMapService _offlineMapService;
  final PoiService _poiService;
  final WeatherService _weatherService;
  final SilentSosAudioService _silentSosAudioService;
  final LocationTransport? _locationTransport;
  final bool enableSilentSosAudio;

  final _uuid = const Uuid();
  final Distance _distance = const Distance();

  StreamSubscription<RideGroup?>? _groupSub;
  StreamSubscription<List<Rider>>? _membersSub;
  StreamSubscription<List<RidePin>>? _pinsSub;
  StreamSubscription<LiveLocationPacket>? _incomingLocSub;
  StreamSubscription<Position>? _gpsSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;

  double _lastGx = 0;
  double _lastGy = 0;
  double _lastGz = 0;
  DateTime? _lastLocationSentAt;

  RideGroup? _group;
  RideGroup? get group => _group;

  List<Rider> _members = const [];
  List<Rider> get members => _members;

  List<RidePin> _pins = const [];
  List<RidePin> get pins => _pins;

  final List<LatLng> _trail = [];
  String? _statusMessage;
  String? get statusMessage => _statusMessage;
  List<LatLng> get trail => List.unmodifiable(_trail);

  List<PackAlert> _packAlerts = const [];
  List<PackAlert> get packAlerts => _packAlerts;

  bool _isTrackingLive = false;
  bool get isTrackingLive => _isTrackingLive;

  bool _disposed = false;
  bool _crashAlertPending = false;
  bool get crashAlertPending => _crashAlertPending;

  bool _crashDetectionEnabled = true;
  bool get crashDetectionEnabled => _crashDetectionEnabled;
  bool get isCrashDetectionActive => _crashDetectionEnabled && _isTrackingLive;

  SosDispatchResult? _lastSosResult;
  SosDispatchResult? get lastSosResult => _lastSosResult;

  void setCrashDetectionEnabled(bool enabled) {
    _crashDetectionEnabled = enabled;
    if (!enabled) {
      _crashDetector.reset();
      _crashAlertPending = false;
    }
    notifyListeners();
  }

  bool _needsBatteryExemption = false;
  bool get needsBatteryExemption => _needsBatteryExemption;

  String? _sosBanner;
  String? get sosBanner => _sosBanner;

  RideRoute? _activeRoute;
  RideRoute? get activeRoute => _activeRoute;

  LatLng? _activeDestination;
  LatLng? get activeDestination => _activeDestination;

  List<OfflineMapRegion> _offlineRegions = const [];
  List<OfflineMapRegion> get offlineRegions => _offlineRegions;

  List<RidePoi> _nearbyPois = const [];
  List<RidePoi> get nearbyPois => _nearbyPois;

  RideWeatherSummary? _weather;
  RideWeatherSummary? get weather => _weather;

  bool _showStopsOverlay = true;
  bool get showStopsOverlay => _showStopsOverlay;

  LatLng? _deviceLocation;
  bool _hasRealGpsFix = false;
  bool get hasRealGpsFix => _hasRealGpsFix;

  String _mapStyleUrl = 'https://tiles.openfreemap.org/styles/liberty';
  String get mapStyleUrl => _mapStyleUrl;

  VoidCallback? onCrashCountdownRequested;
  void Function(LatLng target)? onLocationUpdated;

  LatLng get centerPoint {
    if (_deviceLocation != null) return _deviceLocation!;
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    if (self != null) return LatLng(self.lat, self.lng);
    if (_members.isNotEmpty) return LatLng(_members.first.lat, _members.first.lng);
    return const LatLng(12.9716, 77.5946);
  }

  double get averagePackSpeed {
    if (_members.isEmpty) return 0;
    final total = _members.fold<double>(0, (sum, r) => sum + r.speedKmh);
    return total / _members.length;
  }

  double distanceFromSelfKm(Rider other) {
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    if (self == null || other.uid == self.uid) return 0.0;
    return _distance.as(
      LengthUnit.Kilometer,
      LatLng(self.lat, self.lng),
      LatLng(other.lat, other.lng),
    );
  }

  void _init() {
    _incomingLocSub = _locationTransport?.incomingLocations.listen((pkt) {
      if (pkt.uid == _rideRepository.currentUserId) return;
      final idx = _members.indexWhere((m) => m.uid == pkt.uid);
      if (idx != -1) {
        final updated = List<Rider>.from(_members);
        updated[idx] = updated[idx].copyWith(
          lat: pkt.lat,
          lng: pkt.lng,
          speedKmh: pkt.speedKmh,
          heading: pkt.heading,
          updatedAt: pkt.timestamp,
        );
        _members = updated;
      } else {
        _members = [
          ..._members,
          Rider(
            uid: pkt.uid,
            displayName: 'Member',
            bikeName: '',
            intercomBrand: 'Phone / Earbuds',
            lat: pkt.lat,
            lng: pkt.lng,
            speedKmh: pkt.speedKmh,
            heading: pkt.heading,
            updatedAt: pkt.timestamp,
          ),
        ];
      }
      _packAlerts = _packMonitor.evaluate(members: _members);
      notifyListeners();
    });

    _groupSub = _rideRepository.watchCurrentGroup().listen((group) {
      _group = group;
      if (group != null) {
        _membersSub?.cancel();
        _pinsSub?.cancel();
        final transport = _locationTransport;
        if (transport != null &&
            transport.connectionState != LocationConnectionState.connected &&
            transport.connectionState != LocationConnectionState.connecting) {
          transport.connect(group.code);
        }
        _membersSub = _rideRepository.watchMembers(group.id).listen((list) {
          _members = list;
          _packAlerts = _packMonitor.evaluate(members: list);
          final self = list.where((m) => m.isCurrentUser).firstOrNull;
          if (self != null) {
            final pt = LatLng(self.lat, self.lng);
            if (_trail.isEmpty || _trail.last != pt) {
              _trail.add(pt);
              if (_trail.length > 100) _trail.removeAt(0);
            }
          }
          notifyListeners();
        });
        _pinsSub = _rideRepository.watchPins(group.id).listen((list) {
          _pins = list;
          notifyListeners();
        });
      } else {
        _membersSub?.cancel();
        _pinsSub?.cancel();
        _members = const [];
        _pins = const [];
        _packAlerts = const [];
        _locationTransport?.disconnect();
      }
      notifyListeners();
    });
    _initCurrentLocation();
    _loadNavigationExtras();
  }

  Future<void> _initCurrentLocation() async {
    final pos = await _locationService.getCurrentPosition();
    if (pos == null) return;
    _deviceLocation = LatLng(pos.latitude, pos.longitude);
    _hasRealGpsFix = true;
    onLocationUpdated?.call(_deviceLocation!);
    if (_group != null) {
      await _rideRepository.updateSelfState(
        rideId: _group!.id,
        lat: pos.latitude,
        lng: pos.longitude,
        speedKmh: (pos.speed * 3.6).clamp(0.0, 260.0),
        heading: pos.heading,
      );
    }
    notifyListeners();
    await _loadNavigationExtras();
  }

  Future<void> recenterToCurrentLocation() async {
    final pos = await _locationService.getCurrentPosition();
    if (pos != null) {
      _deviceLocation = LatLng(pos.latitude, pos.longitude);
      _hasRealGpsFix = true;
      onLocationUpdated?.call(_deviceLocation!);
      notifyListeners();
    } else {
      onLocationUpdated?.call(centerPoint);
    }
  }

  void setMapStyle(String styleUrl) {
    _mapStyleUrl = styleUrl;
    notifyListeners();
  }

  Future<void> setDestination(LatLng? destination) async {
    _activeDestination = destination;
    if (destination == null) {
      _activeRoute = null;
      notifyListeners();
      return;
    }
    _activeRoute = await _routingService.computeRoute(
      origin: centerPoint,
      destination: destination,
    );
    notifyListeners();
  }

  Future<void> _loadNavigationExtras() async {
    _offlineRegions = await _offlineMapService.listRegions();
    final destination = _activeDestination;
    if (destination != null) {
      _activeRoute = await _routingService.computeRoute(
        origin: centerPoint,
        destination: destination,
      );
    }
    _nearbyPois = await _poiService.fetchStopsNearRoute(center: centerPoint);
    _weather = await _weatherService.fetchRouteWeather(
      lat: centerPoint.latitude,
      lng: centerPoint.longitude,
    );
    notifyListeners();
  }

  void toggleStopsOverlay() {
    _showStopsOverlay = !_showStopsOverlay;
    notifyListeners();
  }

  void importGpxRoute(String gpxXml) {
    _activeRoute = RideRoute.fromGpxString(gpxXml);
    notifyListeners();
  }

  String? exportActiveRouteGpx() => _activeRoute?.toGpxString();

  Future<void> downloadOfflineRegion(OfflineMapRegion region) async {
    await for (final progress in _offlineMapService.downloadRegion(region)) {
      _offlineRegions = _offlineRegions
          .map(
            (r) => r.id == region.id
                ? r.copyWith(
                    downloadProgress: progress,
                    isDownloaded: progress >= 1.0,
                  )
                : r,
          )
          .toList();
      notifyListeners();
    }
    _offlineRegions = await _offlineMapService.listRegions();
    notifyListeners();
  }

  Future<void> deleteOfflineRegion(String regionId) async {
    await _offlineMapService.deleteRegion(regionId);
    _offlineRegions = await _offlineMapService.listRegions();
    notifyListeners();
  }

  Future<void> toggleLiveGps() async {
    final currentGroup = _group;
    if (currentGroup == null) return;

    if (_isTrackingLive) {
      await _gpsSub?.cancel();
      await _accelSub?.cancel();
      await _gyroSub?.cancel();
      _gpsSub = null;
      _accelSub = null;
      _gyroSub = null;
      await _backgroundRideService.stopRideForegroundService();
      _isTrackingLive = false;
      notifyListeners();
      return;
    }

    final ok = await _locationService.ensureLocationPermission();
    if (!ok) {
      _isTrackingLive = false;
      _statusMessage =
          'Location permission is required to start live GPS tracking.';
      notifyListeners();
      return;
    }

    await _backgroundRideService.startRideForegroundService(currentGroup.name);
    final ignoring = await _backgroundRideService.isIgnoringBatteryOptimizations();
    _needsBatteryExemption = !ignoring;

    _startCrashSensors();

    final transport = _locationTransport;
    if (transport != null &&
        transport.connectionState != LocationConnectionState.connected) {
      await transport.connect(currentGroup.code);
    }

    final initial = await _locationService.getCurrentPosition();
    if (initial != null) {
      await _sendThrottledPosition(currentGroup.id, initial, force: true);
    }

    _gpsSub = _locationService.watchPosition().listen((pos) {
      _sendThrottledPosition(currentGroup.id, pos);
    });
    _isTrackingLive = true;
    notifyListeners();
  }

  /// Cost & battery control: send GPS only every 5-10 seconds and only while moving.
  Future<void> _sendThrottledPosition(
    String rideId,
    Position pos, {
    bool force = false,
  }) async {
    final speedKmh = (pos.speed * 3.6).clamp(0.0, 260.0);
    _crashDetector.updateGpsSpeed(speedKmh);
    final now = DateTime.now();
    if (!force) {
      if (speedKmh < 3.0) return; // Don't spam updates while parked
      final minInterval = speedKmh > 40 ? 5 : 9;
      if (_lastLocationSentAt != null &&
          now.difference(_lastLocationSentAt!).inSeconds < minInterval) {
        return;
      }
    }
    _lastLocationSentAt = now;
    final transport = _locationTransport;
    if (transport != null &&
        transport.connectionState == LocationConnectionState.connected) {
      await transport.publish(
        LiveLocationPacket(
          uid: _rideRepository.currentUserId,
          lat: pos.latitude,
          lng: pos.longitude,
          speedKmh: speedKmh,
          heading: pos.heading,
          timestamp: now,
        ),
      );
    }
    await _rideRepository.updateSelfState(
      rideId: rideId,
      lat: pos.latitude,
      lng: pos.longitude,
      speedKmh: speedKmh,
      heading: pos.heading,
    );
  }

  void _startCrashSensors() {
    try {
      _gyroSub = gyroscopeEventStream().listen((g) {
        _lastGx = g.x;
        _lastGy = g.y;
        _lastGz = g.z;
      });
      _accelSub = accelerometerEventStream().listen((a) {
        if (!_crashDetectionEnabled) return;
        final confirmed = _crashDetector.processSample(
          ImuSample(
            ax: a.x,
            ay: a.y,
            az: a.z,
            gx: _lastGx,
            gy: _lastGy,
            gz: _lastGz,
            timestamp: DateTime.now(),
          ),
        );
        if (confirmed && !_crashAlertPending) {
          _crashAlertPending = true;
          notifyListeners();
          onCrashCountdownRequested?.call();
        }
      });
    } catch (_) {
      // Headless tests / platforms without IMU sensors.
    }
  }

  void clearCrashAlert() {
    _crashAlertPending = false;
    _crashDetector.reset();
    notifyListeners();
  }

  Future<void> requestBatteryExemption() async {
    await _backgroundRideService.requestBatteryOptimizationExemption();
    _needsBatteryExemption = false;
    notifyListeners();
  }

  Future<SosDispatchResult> triggerSos({
    bool silent = false,
    String source = 'manual',
  }) async {
    final pos = centerPoint;
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    final card = await _emergencyCardRepository.loadCard();

    if (silent && enableSilentSosAudio && card.recordSilentAudioOnSos) {
      await _silentSosAudioService.startRecording(
        consentGranted: true,
        maxSeconds: 30,
      );
    }

    await dropPin(
      RidePinType.sos,
      customLabel: silent ? 'Silent SOS ($source)' : 'SOS Alert ($source)',
    );

    final result = await _sosService.sendSosAlert(
      riderName: self?.displayName ?? 'Rider',
      lat: pos.latitude,
      lng: pos.longitude,
      card: card,
      silent: silent,
      roomCode: _group?.code ?? '',
      tripId: _group?.id ?? '',
    );
    _lastSosResult = result;
    _sosBanner = result.summary;
    _crashAlertPending = false;
    _crashDetector.reset();
    notifyListeners();
    return result;
  }

  Future<void> call112() async {
    await _sosService.callEmergency112();
  }

  Future<void> dropPin(RidePinType type, {String? customLabel}) async {
    final currentGroup = _group;
    if (currentGroup == null) return;
    final self = _members.where((m) => m.isCurrentUser).firstOrNull;
    final pos = centerPoint;

    final pin = RidePin(
      id: _uuid.v4(),
      type: type,
      label: customLabel ?? type.label,
      lat: pos.latitude,
      lng: pos.longitude,
      createdBy: _rideRepository.currentUserId,
      createdByName: self?.displayName ?? 'You',
      createdAt: DateTime.now(),
    );
    await _rideRepository.addPin(currentGroup.id, pin);
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _groupSub?.cancel();
    _membersSub?.cancel();
    _pinsSub?.cancel();
    _incomingLocSub?.cancel();
    _gpsSub?.cancel();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    super.dispose();
  }
}
