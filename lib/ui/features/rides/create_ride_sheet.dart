import 'package:flutter/material.dart';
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
  });

  final String groupName;
  final String startPoint;
  final String destination;
  final bool inviteOnly;
  final TripVehicleType vehicleType;
  final bool enableHelmetIntercom;
}

class CreateRideSheet extends StatefulWidget {
  const CreateRideSheet({
    super.key,
    required this.onCreateRide,
  });

  final Future<void> Function(CreateRideResult result) onCreateRide;

  @override
  State<CreateRideSheet> createState() => _CreateRideSheetState();
}

class _CreateRideSheetState extends State<CreateRideSheet> {
  final _nameCtrl = TextEditingController();
  final _startCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  bool _inviteOnly = true;
  TripVehicleType _vehicleType = TripVehicleType.bike;
  bool _enableHelmetIntercom = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _startCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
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
          enableHelmetIntercom:
              _vehicleType == TripVehicleType.bike ? _enableHelmetIntercom : false,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not create trip: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBike = _vehicleType == TripVehicleType.bike;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Create Group Trip',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Generate a 6-character code & QR invite for your group.',
              style: TextStyle(fontSize: 13, color: AlongsideTheme.slate),
            ),
            const SizedBox(height: 14),
            const Text(
              'Vehicle / Travel Type',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: TripVehicleType.values.map((type) {
                final selected = type == _vehicleType;
                return ChoiceChip(
                  avatar: Icon(type.icon, size: 16),
                  label: Text(type.label),
                  selected: selected,
                  onSelected: (_) => setState(() => _vehicleType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Trip / Group Name *',
                hintText: 'e.g. Weekend Hill Trip',
                prefixIcon: Icon(_vehicleType.icon),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _startCtrl,
              decoration: const InputDecoration(
                labelText: 'Start Point (Optional)',
                hintText: 'e.g. City Center',
                prefixIcon: Icon(Icons.trip_origin_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _destCtrl,
              decoration: const InputDecoration(
                labelText: 'Destination (Optional)',
                hintText: 'e.g. Nandi Hills',
                prefixIcon: Icon(Icons.flag_rounded),
              ),
            ),
            const SizedBox(height: 8),
            if (isBike)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _enableHelmetIntercom,
                onChanged: (v) => setState(() => _enableHelmetIntercom = v),
                title: const Text(
                  'Helmet Intercom Mode',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                subtitle: const Text(
                  'Optimize Bluetooth SCO routing for helmet headsets.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _inviteOnly,
              onChanged: (v) => setState(() => _inviteOnly = v),
              title: const Text(
                'Invite-Only Privacy',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: const Text(
                'Only travelers with your code, QR, or link can join.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AlongsideTheme.emergencyRed,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_rounded),
                label: Text(_submitting ? 'Creating...' : 'Create Trip & Get Code'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
