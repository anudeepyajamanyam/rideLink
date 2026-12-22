import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:share_plus/share_plus.dart';
import '../../../../data/services/poi_service.dart';
import '../../../../domain/models/ride_pin.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../../safety/crash_countdown_dialog.dart';
import '../view_models/tracking_view_model.dart';
import 'offline_maps_sheet.dart';

class TrackingView extends StatefulWidget {
  const TrackingView({
    super.key,
    required this.viewModel,
    this.useTestMapPlaceholder = false,
  });

  final TrackingViewModel viewModel;
  final bool useTestMapPlaceholder;

  @override
  State<TrackingView> createState() => _TrackingViewState();
}

class _TrackingViewState extends State<TrackingView> {
  ml.MapLibreMapController? _mlController;
  bool _mapStyleLoaded = false;

  // Hold-to-SOS state (prevents accidental single-tap SOS)
  Timer? _sosHoldTimer;
  double _sosHoldProgress = 0.0;
  bool _isHoldingSos = false;

  bool get _supportsNativeMapLibre {
    if (widget.useTestMapPlaceholder) return false;
    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    // Also guard against Flutter widget test binding
    final isTestBinding =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    return isMobile && !isTestBinding;
  }

  @override
  void initState() {
    super.initState();
    widget.viewModel.onCrashCountdownRequested = _showCrashCountdown;
    widget.viewModel.onLocationUpdated = (target) => _recenterMap(target);
  }

  @override
  void dispose() {
    _sosHoldTimer?.cancel();
    widget.viewModel.onCrashCountdownRequested = null;
    widget.viewModel.onLocationUpdated = null;
    super.dispose();
  }

  Future<void> _showCrashCountdown() async {
    if (!mounted) return;
    final shouldSend = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const CrashCountdownDialog(initialSeconds: 20),
    );
    if (!mounted) return;
    if (shouldSend == true) {
      await widget.viewModel.triggerSos();
    } else {
      widget.viewModel.clearCrashAlert();
    }
  }

  void _startSosHold() {
    if (_isHoldingSos) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isHoldingSos = true;
      _sosHoldProgress = 0.0;
    });

    const totalMs = 2200;
    const tickMs = 50;
    _sosHoldTimer?.cancel();
    _sosHoldTimer = Timer.periodic(const Duration(milliseconds: tickMs), (t) {
      if (!mounted || !_isHoldingSos) {
        t.cancel();
        return;
      }
      final next = _sosHoldProgress + (tickMs / totalMs);
      if (next >= 1.0) {
        t.cancel();
        setState(() {
          _isHoldingSos = false;
          _sosHoldProgress = 0.0;
        });
        HapticFeedback.heavyImpact();
        widget.viewModel.triggerSos();
      } else {
        setState(() => _sosHoldProgress = next);
      }
    });
  }

  void _cancelSosHold() {
    _sosHoldTimer?.cancel();
    if (!_isHoldingSos && _sosHoldProgress == 0) return;
    setState(() {
      _isHoldingSos = false;
      _sosHoldProgress = 0.0;
    });
  }

  Future<void> _syncMapLibreOverlays(TrackingViewModel vm) async {
    final ctrl = _mlController;
    if (ctrl == null) return;
    try {
      await ctrl.clearLines();
      await ctrl.clearCircles();

      final route = vm.activeRoute;
      if (route != null && route.points.length >= 2) {
        await ctrl.addLine(
          ml.LineOptions(
            geometry: route.points
                .map((p) => ml.LatLng(p.latitude, p.longitude))
                .toList(),
            lineColor: '#D94A16',
            lineWidth: 4.5,
            lineOpacity: 0.85,
          ),
        );
      }

      for (final rider in vm.members) {
        await ctrl.addCircle(
          ml.CircleOptions(
            geometry: ml.LatLng(rider.lat, rider.lng),
            circleRadius: rider.isCurrentUser ? 9 : 7,
            circleColor: rider.isCurrentUser ? '#D94A16' : '#17181C',
            circleStrokeWidth: 2.5,
            circleStrokeColor: '#FFFFFF',
          ),
        );
      }

      for (final pin in vm.pins) {
        await ctrl.addCircle(
          ml.CircleOptions(
            geometry: ml.LatLng(pin.lat, pin.lng),
            circleRadius: 7,
            circleColor: pin.type == RidePinType.sos ? '#D92638' : '#0E8A5E',
            circleStrokeWidth: 2,
            circleStrokeColor: '#FFFFFF',
          ),
        );
      }

      if (vm.showStopsOverlay) {
        for (final poi in vm.nearbyPois) {
          final color = switch (poi.category) {
            PoiCategory.fuel => '#F59E0B',
            PoiCategory.hospital => '#EF4444',
            PoiCategory.mechanic => '#8B5CF6',
            _ => '#06B6D4',
          };
          await ctrl.addCircle(
            ml.CircleOptions(
              geometry: ml.LatLng(
                poi.location.latitude,
                poi.location.longitude,
              ),
              circleRadius: 6,
              circleColor: color,
              circleStrokeWidth: 1.5,
              circleStrokeColor: '#FFFFFF',
            ),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _recenterMap(ll.LatLng center) async {
    final ctrl = _mlController;
    if (ctrl == null) return;
    try {
      await ctrl.animateCamera(
        ml.CameraUpdate.newLatLngZoom(
          ml.LatLng(center.latitude, center.longitude),
          14.2,
        ),
      );
    } catch (_) {}
  }

  Future<void> _showMapStyleSheet(TrackingViewModel vm) async {
    const styles = [
      (
        name: 'OpenFreeMap Liberty (Daylight)',
        url: 'https://tiles.openfreemap.org/styles/liberty',
      ),
      (
        name: 'OpenFreeMap Bright (Crisp)',
        url: 'https://tiles.openfreemap.org/styles/bright',
      ),
      (
        name: 'OpenFreeMap Positron (Minimal)',
        url: 'https://tiles.openfreemap.org/styles/positron',
      ),
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AlongsideTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Open-Source Map Styles',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Powered by MapLibre GL + OpenFreeMap + OpenStreetMap (no API key).',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AlongsideTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              ...styles.map(
                (s) => ListTile(
                  title: Text(s.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: vm.mapStyleUrl == s.url
                      ? const Icon(Icons.check_circle_rounded,
                          color: AlongsideTheme.accentAmber)
                      : null,
                  onTap: () {
                    vm.setMapStyle(s.url);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRideInfoSheet(TrackingViewModel vm) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AlongsideTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5CFC4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  vm.group?.name ?? 'Live Ride Info',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'GPS: ${vm.centerPoint.latitude.toStringAsFixed(4)}, ${vm.centerPoint.longitude.toStringAsFixed(4)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AlongsideTheme.textSecondary,
                  ),
                ),
                if (vm.weather != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AlongsideTheme.accentSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      vm.weather!.toBannerText(
                        remainingKm: vm.activeRoute?.totalDistanceKm,
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'NEARBY STOPS ALONG ROUTE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: AlongsideTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ...vm.nearbyPois.map(
                  (p) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.place_rounded,
                      color: p.isWellLitSafeStop
                          ? AlongsideTheme.accentGreen
                          : AlongsideTheme.accentAmber,
                    ),
                    title: Text(
                      p.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${p.category.label}${p.isWellLitSafeStop ? ' · Safe stop' : ''}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openOfflineMaps() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AlongsideTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => OfflineMapsSheet(viewModel: widget.viewModel),
    );
  }

  Future<void> _exportGpx() async {
    final gpx = widget.viewModel.exportActiveRouteGpx();
    if (gpx == null) return;
    try {
      await Share.share(gpx, subject: 'Alongside Route GPX');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final center = vm.centerPoint;
        final route = vm.activeRoute;

        return Scaffold(
          body: Stack(
            children: [
              // MapLibre GL + OpenFreeMap vector tiles (with clean fallback in tests/desktop)
              if (_supportsNativeMapLibre)
                ml.MapLibreMap(
                  key: ValueKey(vm.mapStyleUrl),
                  styleString: vm.mapStyleUrl,
                  initialCameraPosition: ml.CameraPosition(
                    target: ml.LatLng(center.latitude, center.longitude),
                    zoom: 14.5,
                  ),
                  myLocationEnabled: true,
                  myLocationTrackingMode:
                      ml.MyLocationTrackingMode.tracking,
                  onMapCreated: (ctrl) {
                    _mlController = ctrl;
                  },
                  onStyleLoadedCallback: () {
                    if (mounted) setState(() => _mapStyleLoaded = true);
                    _syncMapLibreOverlays(vm);
                    _recenterMap(vm.centerPoint);
                  },
                )
              else
                _VectorStyleFallbackMap(
                  center: center,
                  members: vm.members,
                  pins: vm.pins,
                  route: route,
                  pois: vm.showStopsOverlay ? vm.nearbyPois : const [],
                ),

              if (_supportsNativeMapLibre && !_mapStyleLoaded)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 28),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.cardDark.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: AlongsideTheme.softShadow,
                        ),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              size: 28,
                              color: AlongsideTheme.accentAmber,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Loading map tiles…',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AlongsideTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'If blank, check internet or use Offline Maps.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AlongsideTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Floating Top Telemetry + Weather + Pack Alerts
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.cardDark,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: AlongsideTheme.softShadow,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    vm.group?.name ?? 'Live Ride Map',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15.5,
                                      color: AlongsideTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${vm.members.length} riders · Avg ${vm.averagePackSpeed.round()} km/h'
                                    '${route != null ? ' · ${route.totalDistanceKm.toStringAsFixed(0)} km' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AlongsideTheme.textSecondary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TactileScale(
                              onTap: vm.toggleLiveGps,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AlongsideTheme.accentGreenSoft,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: vm.isTrackingLive
                                            ? AlongsideTheme.accentGreen
                                            : AlongsideTheme.accentGreen
                                                .withValues(alpha: 0.45),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      vm.isTrackingLive ? 'LIVE' : 'START',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: AlongsideTheme.accentGreen,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (vm.weather != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AlongsideTheme.cardDark.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: AlongsideTheme.softShadow,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.wb_twilight_rounded,
                                size: 16,
                                color: AlongsideTheme.accentAmber,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  vm.weather!.toBannerText(
                                    remainingKm: route?.totalDistanceKm,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AlongsideTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (vm.packAlerts.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: AlongsideTheme.softShadow,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: AlongsideTheme.accentWarn,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  vm.packAlerts.first.message,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AlongsideTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (vm.sosBanner != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AlongsideTheme.accentRed,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            vm.sosBanner!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // OSM attribution required by Rule 4
              const Positioned(
                left: 14,
                bottom: 142,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xCCFFFFFF),
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(
                        fontSize: 10,
                        color: AlongsideTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),

              // Right-side 112 Call + Hold-to-SOS
              Positioned(
                right: 18,
                bottom: 150,
                child: Column(
                  children: [
                    TactileScale(
                      onTap: vm.call112,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AlongsideTheme.cardDark,
                          shape: BoxShape.circle,
                          boxShadow: AlongsideTheme.softShadow,
                        ),
                        child: const Center(
                          child: Text(
                            '112',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AlongsideTheme.accentRed,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTapDown: (_) => _startSosHold(),
                      onTapUp: (_) => _cancelSosHold(),
                      onTapCancel: _cancelSosHold,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 64,
                            height: 64,
                            child: CircularProgressIndicator(
                              value: _isHoldingSos ? _sosHoldProgress : 0,
                              strokeWidth: 4,
                              color: Colors.white,
                              backgroundColor: Colors.transparent,
                            ),
                          ),
                          Container(
                            width: 58,
                            height: 58,
                            decoration: const BoxDecoration(
                              color: AlongsideTheme.accentRed,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x33D92638),
                                  blurRadius: 18,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                _isHoldingSos ? 'HOLD' : 'SOS',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Quick-Pin + Offline Maps + Stops + GPX Bar
              Positioned(
                left: 18,
                right: 18,
                bottom: 94,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _MapPinChip(
                        label: 'Ride Info',
                        onTap: () => _showRideInfoSheet(vm),
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Recenter',
                        onTap: () => vm.recenterToCurrentLocation(),
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Map Style',
                        onTap: () => _showMapStyleSheet(vm),
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Offline maps',
                        onTap: _openOfflineMaps,
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: vm.showStopsOverlay ? 'Hide stops' : 'Stops',
                        onTap: vm.toggleStopsOverlay,
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Export GPX',
                        onTap: _exportGpx,
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Fuel',
                        onTap: () => vm.dropPin(RidePinType.fuel),
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Chai stop',
                        onTap: () => vm.dropPin(RidePinType.rest),
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Hazard',
                        onTap: () => vm.dropPin(RidePinType.hazard),
                      ),
                      const SizedBox(width: 8),
                      _MapPinChip(
                        label: 'Regroup',
                        onTap: () => vm.dropPin(RidePinType.regroup),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VectorStyleFallbackMap extends StatelessWidget {
  const _VectorStyleFallbackMap({
    required this.center,
    required this.members,
    required this.pins,
    required this.route,
    required this.pois,
  });

  final ll.LatLng center;
  final List<dynamic> members;
  final List<RidePin> pins;
  final dynamic route;
  final List<dynamic> pois;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFEAECE6),
      child: Stack(
        children: [
          // Subtle vector road grid
          CustomPaint(
            size: Size.infinite,
            painter: _VectorRoadPainter(),
          ),
          // Center rider pills preview
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...members.take(4).map((r) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: r.isCurrentUser
                            ? AlongsideTheme.accentAmber
                            : AlongsideTheme.cardDark,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AlongsideTheme.softShadow,
                      ),
                      child: Text(
                        '${r.displayName.split(' ').first} · ${r.speedKmh.round()}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: r.isCurrentUser
                              ? Colors.white
                              : AlongsideTheme.textPrimary,
                        ),
                      ),
                    ),
                  );
                }),
                if (pois.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: pois
                        .map<Widget>(
                          (p) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AlongsideTheme.accentGreenSoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              '${p.category.label}: ${p.name}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AlongsideTheme.accentGreen,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VectorRoadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final routeLine = Paint()
      ..color = AlongsideTheme.accentAmber
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(size.width * 0.25, size.height * 0.85)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.55,
        size.width * 0.55,
        size.height * 0.4,
      )
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.22,
        size.width * 0.78,
        size.height * 0.08,
      );

    canvas.drawPath(path, road);
    canvas.drawPath(path, routeLine);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MapPinChip extends StatelessWidget {
  const _MapPinChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactileScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: AlongsideTheme.cardDark,
          borderRadius: BorderRadius.circular(24),
          boxShadow: AlongsideTheme.softShadow,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AlongsideTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}
