import 'package:flutter/material.dart';
import '../../core/theme.dart';

class CreateRideResult {
  const CreateRideResult({
    required this.groupName,
    required this.startPoint,
    required this.destination,
    required this.inviteOnly,
  });

  final String groupName;
  final String startPoint;
  final String destination;
  final bool inviteOnly;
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
      setState(() => _error = 'Please enter a ride or crew name.');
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
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not create ride: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
              'Create Group Ride',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Generate a 6-character code & QR invite for your crew.',
              style: TextStyle(fontSize: 13, color: RideLinkTheme.slate),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Ride / Group Name *',
                hintText: 'e.g. Nandi Hills Sunrise Run',
                prefixIcon: Icon(Icons.two_wheeler_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _startCtrl,
              decoration: const InputDecoration(
                labelText: 'Start Point (Optional)',
                hintText: 'e.g. Hebbal Flyover',
                prefixIcon: Icon(Icons.trip_origin_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _destCtrl,
              decoration: const InputDecoration(
                labelText: 'Destination (Optional)',
                hintText: 'e.g. Nandi Hills Top',
                prefixIcon: Icon(Icons.flag_rounded),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _inviteOnly,
              onChanged: (v) => setState(() => _inviteOnly = v),
              title: const Text(
                'Invite-Only Privacy',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: const Text(
                'Only riders with your code, QR, or link can join.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: RideLinkTheme.emergencyRed,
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
                label: Text(_submitting ? 'Creating...' : 'Create Ride & Get Code'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
