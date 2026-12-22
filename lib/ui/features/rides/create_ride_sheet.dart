import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../domain/models/garage_item.dart';
import '../../../services/nominatim_service.dart';
import '../../core/theme.dart';

enum TripVehicleType {
  bike('Bike', Icons.two_wheeler_rounded),
  car('Car', Icons.directions_car_rounded),
  bus('Bus', Icons.directions_bus_rounded),
  walk('Walk', Icons.directions_walk_rounded),
  other('Other', Icons.explore_rounded);

  const TripVehicleType(this.label, this.icon);
  final String label;
  final IconData icon;
}

class CreateRideResult {
  const CreateRideResult({
    required this.groupName,
    required this.startPoint,
    required this.destination,
    required this.inviteOnly,
    this.vehicleType = TripVehicleType.bike,
    this.enableHelmetIntercom = true,
    this.startTime,
    this.existingId,
  });

  final String groupName;
  final String startPoint;
  final String destination;
  final bool inviteOnly;
  final TripVehicleType vehicleType;
  final bool enableHelmetIntercom;
  final DateTime? startTime;
  final String? existingId;
}

class CreateRideSheet extends StatefulWidget {
  const CreateRideSheet({
    super.key,
    required this.onCreateRide,
    this.initialTrip,
    this.nominatimService,
  });

  final Future<void> Function(CreateRideResult result) onCreateRide;
  final ScheduledRide? initialTrip;
  final NominatimService? nominatimService;

  @override
  State<CreateRideSheet> createState() => _CreateRideSheetState();
}

class _CreateRideSheetState extends State<CreateRideSheet> {
  final _nameCtrl = TextEditingController();
  final _startCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  late final NominatimService _nominatim =
      widget.nominatimService ?? NominatimService();

  bool _inviteOnly = true;
  TripVehicleType _vehicleType = TripVehicleType.bike;
  bool _enableHelmetIntercom = true;
  bool _submitting = false;
  DateTime _startTime = DateTime.now().add(const Duration(days: 1));
  String? _error;

  Timer? _startDebounce;
  Timer? _destDebounce;
  List<NominatimPlace> _startSuggestions = const [];
  List<NominatimPlace> _destSuggestions = const [];

  @override
  void initState() {
    super.initState();
    final existing = widget.initialTrip;
    if (existing != null) {
      _nameCtrl.text = existing.title;
      _startCtrl.text = existing.meetPoint;
      _startTime = existing.startTime;
    }
  }

  @override
  void dispose() {
    _startDebounce?.cancel();
    _destDebounce?.cancel();
    _nameCtrl.dispose();
    _startCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
  }

  void _onStartChanged(String value) {
    _startDebounce?.cancel();
    _startDebounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await _nominatim.search(value);
      if (mounted) setState(() => _startSuggestions = results);
    });
  }

  void _onDestChanged(String value) {
    _destDebounce?.cancel();
    _destDebounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await _nominatim.search(value);
      if (mounted) setState(() => _destSuggestions = results);
    });
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _startTime.isBefore(now) ? now : _startTime,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startTime),
    );
    if (time == null || !mounted) return;
    setState(() {
      _startTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a trip or group name.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onCreateRide(
        CreateRideResult(
          groupName: name,
          startPoint: _startCtrl.text.trim(),
          destination: _destCtrl.text.trim(),
          inviteOnly: _inviteOnly,
          vehicleType: _vehicleType,
          enableHelmetIntercom: _vehicleType == TripVehicleType.bike
              ? _enableHelmetIntercom
              : false,
          startTime: _startTime,
          existingId: widget.initialTrip?.id,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not save trip: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBike = _vehicleType == TripVehicleType.bike;
    final isEditing = widget.initialTrip != null;
    final dateFmt = DateFormat('EEE, d MMM · h:mm a');

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 14,
        bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEditing ? 'Edit Trip' : 'Create Group Trip',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              isEditing
                  ? 'Update trip details saved on your device.'
                  : 'Saves to Upcoming Trips and starts a live room.',
              style: const TextStyle(fontSize: 12, color: AlongsideTheme.slate),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: TripVehicleType.values.map((type) {
                final selected = type == _vehicleType;
                return ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(type.icon, size: 14),
                  label: Text(type.label, style: const TextStyle(fontSize: 12)),
                  selected: selected,
                  onSelected: (_) => setState(() => _vehicleType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Trip / Group Name *',
                hintText: 'e.g. Weekend Hill Trip',
                prefixIcon: Icon(_vehicleType.icon, size: 18),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _startCtrl,
              onChanged: _onStartChanged,
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Start Point (OSM search)',
                hintText: 'Type 3+ letters…',
                prefixIcon: Icon(Icons.trip_origin_rounded, size: 18),
              ),
            ),
            if (_startSuggestions.isNotEmpty)
              _SuggestionsList(
                items: _startSuggestions,
                onSelect: (p) {
                  setState(() {
                    _startCtrl.text = p.shortName;
                    _startSuggestions = const [];
                  });
                },
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _destCtrl,
              onChanged: _onDestChanged,
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Destination (OSM search)',
                hintText: 'Type 3+ letters…',
                prefixIcon: Icon(Icons.flag_rounded, size: 18),
              ),
            ),
            if (_destSuggestions.isNotEmpty)
              _SuggestionsList(
                items: _destSuggestions,
                onSelect: (p) {
                  setState(() {
                    _destCtrl.text = p.shortName;
                    _destSuggestions = const [];
                  });
                },
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickDateTime,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(42),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.schedule_rounded, size: 16),
              label: Text(
                dateFmt.format(_startTime),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
            if (isBike)
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _enableHelmetIntercom,
                onChanged: (v) => setState(() => _enableHelmetIntercom = v),
                title: const Text(
                  'Helmet Intercom Mode',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                subtitle: const Text(
                  'Optimize Bluetooth SCO routing for helmet headsets.',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _inviteOnly,
              onChanged: (v) => setState(() => _inviteOnly = v),
              title: const Text(
                'Invite-only room',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
              subtitle: const Text(
                'Only people with the code or link can join.',
                style: TextStyle(fontSize: 11.5),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AlongsideTheme.emergencyRed,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(
                  _submitting
                      ? 'Saving…'
                      : (isEditing ? 'Save Changes' : 'Create Trip & Room'),
                  style: const TextStyle(fontSize: 14.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionsList extends StatelessWidget {
  const _SuggestionsList({required this.items, required this.onSelect});

  final List<NominatimPlace> items;
  final ValueChanged<NominatimPlace> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? AlongsideTheme.hairlineDark
              : AlongsideTheme.hairlineLight,
        ),
      ),
      child: Column(
        children: items.map((p) {
          return ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: const Icon(Icons.place_outlined, size: 16),
            title: Text(
              p.shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              p.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5),
            ),
            onTap: () => onSelect(p),
          );
        }).toList(),
      ),
    );
  }
}
