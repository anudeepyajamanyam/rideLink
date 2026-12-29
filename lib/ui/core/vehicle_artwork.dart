import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Clean, offline, copyright-free Alongside vector card for vehicles & pillion.
/// Replaces external `Image.network` Wikipedia/web photo lookups.
class VehicleArtwork extends StatelessWidget {
  const VehicleArtwork({
    super.key,
    required this.vehicleLabel,
    this.isPillion = false,
    this.height = 132,
    this.compact = false,
  });

  final String vehicleLabel;
  final bool isPillion;
  final double height;
  final bool compact;

  IconData _pickIcon() {
    if (isPillion) return Icons.airline_seat_recline_normal_rounded;
    final lower = vehicleLabel.toLowerCase();
    if (lower.contains('car') ||
        lower.contains('suv') ||
        lower.contains('sedan') ||
        lower.contains('hatch')) {
      return Icons.directions_car_rounded;
    }
    if (lower.contains('bus') ||
        lower.contains('van') ||
        lower.contains('tempo') ||
        lower.contains('coach')) {
      return Icons.directions_bus_rounded;
    }
    if (lower.contains('scooter') ||
        lower.contains('activa') ||
        lower.contains('vespa') ||
        lower.contains('access')) {
      return Icons.electric_scooter_rounded;
    }
    return Icons.two_wheeler_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTop = isDark ? const Color(0xFF231E18) : const Color(0xFF1F1B17);
    final bgBottom = isDark ? const Color(0xFF141210) : const Color(0xFF11100E);
    final icon = _pickIcon();

    if (compact) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bgTop, bgBottom],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AlongsideTheme.brandOrange.withValues(alpha: 0.35),
          ),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: AlongsideTheme.brandOrange,
          size: 24,
        ),
      );
    }

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bgTop, bgBottom],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AlongsideTheme.brandOrange.withValues(alpha: 0.28),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: -18,
            bottom: -18,
            child: Icon(
              icon,
              size: height * 1.05,
              color: AlongsideTheme.brandOrange.withValues(alpha: 0.08),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AlongsideTheme.brandOrange.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 38,
                  color: AlongsideTheme.brandOrange,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  isPillion
                      ? 'Pillion / Passenger'
                      : (vehicleLabel.trim().isEmpty
                          ? 'Your Vehicle'
                          : vehicleLabel.trim()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFF3F1EA),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
