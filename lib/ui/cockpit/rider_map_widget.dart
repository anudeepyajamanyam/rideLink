import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../../domain/models/ride_pin.dart';
import '../../domain/models/rider.dart';
import '../../services/room_sync_service.dart';

class RiderMapWidget extends StatefulWidget {
  const RiderMapWidget({
    super.key,
    required this.roomSync,
    required this.onLocateMe,
    this.forceFallbackMap = false,
  });

  final RoomSyncService roomSync;
  final Future<void> Function() onLocateMe;
  final bool forceFallbackMap;

  @override
  State<RiderMapWidget> createState() => _RiderMapWidgetState();
}

class _RiderMapWidgetState extends State<RiderMapWidget> {
  static const _openFreeMapDarkStyle =
      'https://tiles.openfreemap.org/styles/dark';

  MapLibreMapController? _controller;
  bool _styleReady = false;
  final List<Symbol> _symbols = [];

  @override
  void didUpdateWidget(covariant RiderMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMapSymbols();
  }

  Future<void> _syncMapSymbols() async {
    final ctrl = _controller;
    if (ctrl == null || !_styleReady) return;
    try {
      if (_symbols.isNotEmpty) {
        await ctrl.removeSymbols(_symbols);
        _symbols.clear();
      }
      for (final Rider r in widget.roomSync.members) {
        final sym = await ctrl.addSymbol(
          SymbolOptions(
            geometry: LatLng(r.lat, r.lng),
            textField: r.displayName,
            textSize: 12.0,
            textOffset: const Offset(0, 1.4),
            textColor: '#FFFFFF',
            textHaloColor: '#0A0D12',
            textHaloWidth: 1.5,
          ),
        );
        _symbols.add(sym);
      }
      for (final RidePin p in widget.roomSync.pins) {
        final sym = await ctrl.addSymbol(
          SymbolOptions(
            geometry: LatLng(p.lat, p.lng),
            textField: p.type == RidePinType.fuel
                ? '⛽ ${p.label}'
                : p.type == RidePinType.rest
                    ? '☕ ${p.label}'
                    : p.label,
            textSize: 12.0,
            textColor: p.type == RidePinType.fuel ? '#F59E0B' : '#06B6D4',
            textHaloColor: '#0A0D12',
            textHaloWidth: 1.6,
          ),
        );
        _symbols.add(sym);
      }
    } catch (_) {
      // Ignore transient style reload errors.
    }
  }

  Future<void> _handleLocateMe() async {
    await widget.onLocateMe();
    final pos = widget.roomSync.selfPosition;
    final ctrl = _controller;
    if (pos != null && ctrl != null) {
      await ctrl.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(pos.latitude, pos.longitude),
          15.5,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = widget.roomSync.selfPosition;
    final lat = pos?.latitude ?? 12.9716;
    final lon = pos?.longitude ?? 77.5946;
    final banner = widget.roomSync.activeStopBanner;

    final supportsNativeMap = !widget.forceFallbackMap &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return Stack(
      children: [
        if (supportsNativeMap)
          MapLibreMap(
            styleString: _openFreeMapDarkStyle,
            initialCameraPosition: CameraPosition(
              target: LatLng(lat, lon),
              zoom: 14.5,
            ),
            myLocationEnabled: true,
            myLocationTrackingMode: MyLocationTrackingMode.trackingGps,
            myLocationRenderMode: MyLocationRenderMode.gps,
            compassEnabled: true,
            rotateGesturesEnabled: true,
            onMapCreated: (controller) {
              _controller = controller;
            },
            onStyleLoadedCallback: () {
              _styleReady = true;
              _syncMapSymbols();
            },
          )
        else
          Container(
            color: const Color(0xFF0E141E),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.navigation_rounded,
                  size: 40,
                  color: Color(0xFF38BDF8),
                ),
                const SizedBox(height: 8),
                Text(
                  'Live Map · ${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}',
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),

        // Active Stop / Alert Banner
        if (banner != null)
          Positioned(
            top: 86,
            left: 14,
            right: 14,
            child: Material(
              color: const Color(0xE6131822),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: banner.type == CockpitAlertType.fuelStop
                        ? const Color(0xFFF59E0B)
                        : banner.type == CockpitAlertType.pitStop
                            ? const Color(0xFF06B6D4)
                            : const Color(0xFF10B981),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      banner.type == CockpitAlertType.fuelStop
                          ? Icons.local_gas_station_rounded
                          : banner.type == CockpitAlertType.pitStop
                              ? Icons.local_cafe_rounded
                              : Icons.verified_rounded,
                      color: banner.type == CockpitAlertType.fuelStop
                          ? const Color(0xFFF59E0B)
                          : banner.type == CockpitAlertType.pitStop
                              ? const Color(0xFF06B6D4)
                              : const Color(0xFF10B981),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        banner.placeName != null
                            ? '${banner.riderName}: ${banner.placeName} (${banner.distanceLabel ?? ''})'
                            : '${banner.riderName} says: All good',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.roomSync.clearStopBanner,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // OSM Attribution (lifted above floating cockpit dock)
        Positioned(
          left: 12,
          bottom: 96,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xB30A0D12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 10.5, color: Color(0xFFCBD5E1)),
            ),
          ),
        ),

        // Floating Locate Me FAB (lifted above floating cockpit dock, >=56dp)
        Positioned(
          right: 16,
          bottom: 96,
          child: SizedBox(
            width: 56,
            height: 56,
            child: FloatingActionButton(
              heroTag: 'cockpit_locate_me_fab',
              backgroundColor: const Color(0xFF1E293B),
              foregroundColor: const Color(0xFF38BDF8),
              onPressed: _handleLocateMe,
              child: const Icon(Icons.my_location),
            ),
          ),
        ),
      ],
    );
  }
}
