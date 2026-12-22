import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/services/garage_repository.dart';
import '../../../domain/models/garage_item.dart';
import '../../core/theme.dart';
import '../rides/create_ride_sheet.dart';

class TripsListSheet extends StatelessWidget {
  const TripsListSheet({
    super.key,
    required this.garageRepo,
    required this.useDemo,
    required this.onCreateOrSaveTrip,
  });

  final GarageRepository garageRepo;
  final bool useDemo;
  final Future<void> Function(CreateRideResult result) onCreateOrSaveTrip;

  void _openEditor(BuildContext context, {ScheduledRide? trip}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CreateRideSheet(
        initialTrip: trip,
        onCreateRide: onCreateOrSaveTrip,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('EEE, d MMM · h:mm a');
    return ListenableBuilder(
      listenable: garageRepo,
      builder: (context, _) {
        final trips = garageRepo.scheduledRides;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Trips',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => _openEditor(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('New Trip', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (trips.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No upcoming trips saved yet. Tap "New Trip" to plan one.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AlongsideTheme.slate,
                        ),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.55,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: trips.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final trip = trips[i];
                        return Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            dense: true,
                            title: Text(
                              useDemo ? 'Sample: ${trip.title}' : trip.title,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${dateFmt.format(trip.startTime)}\n${trip.meetPoint}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Edit trip',
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () => _openEditor(ctx, trip: trip),
                                ),
                                IconButton(
                                  tooltip: 'Delete trip',
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AlongsideTheme.emergencyRed,
                                  ),
                                  onPressed: () =>
                                      garageRepo.deleteScheduledRide(trip.id),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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
