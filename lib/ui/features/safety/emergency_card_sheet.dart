import 'package:flutter/material.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../domain/models/emergency_card.dart';
import '../../core/theme.dart';

class EmergencyCardSheet extends StatefulWidget {
  const EmergencyCardSheet({
    super.key,
    required this.repository,
  });

  final EmergencyCardRepository repository;

  @override
  State<EmergencyCardSheet> createState() => _EmergencyCardSheetState();
}

class _EmergencyCardSheetState extends State<EmergencyCardSheet> {
  final _nameCtrl = TextEditingController();
  final _bloodCtrl = TextEditingController();
  final _allergiesCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _contactNameCtrl = TextEditingController();
  final _contactPhoneCtrl = TextEditingController();

  bool _shareOnSos = true;
  bool _showOnLockScreen = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final card = await widget.repository.loadCard();
    if (!mounted) return;
    _nameCtrl.text = card.fullName;
    _bloodCtrl.text = card.bloodGroup;
    _allergiesCtrl.text = card.allergies;
    _notesCtrl.text = card.medicalNotes;
    if (card.contacts.isNotEmpty) {
      _contactNameCtrl.text = card.contacts.first.name;
      _contactPhoneCtrl.text = card.contacts.first.phone;
    }
    setState(() {
      _shareOnSos = card.shareOnSos;
      _showOnLockScreen = card.showOnLockScreen;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bloodCtrl.dispose();
    _allergiesCtrl.dispose();
    _notesCtrl.dispose();
    _contactNameCtrl.dispose();
    _contactPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final contacts = <EmergencyContact>[];
    if (_contactPhoneCtrl.text.trim().isNotEmpty) {
      contacts.add(
        EmergencyContact(
          name: _contactNameCtrl.text.trim().isEmpty
              ? 'Emergency Contact'
              : _contactNameCtrl.text.trim(),
          phone: _contactPhoneCtrl.text.trim(),
        ),
      );
    }

    await widget.repository.saveCard(
      EmergencyCard(
        fullName: _nameCtrl.text.trim(),
        bloodGroup: _bloodCtrl.text.trim(),
        allergies: _allergiesCtrl.text.trim(),
        medicalNotes: _notesCtrl.text.trim(),
        contacts: contacts,
        shareOnSos: _shareOnSos,
        showOnLockScreen: _showOnLockScreen,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: !_loaded
          ? const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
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
                  const Text(
                    'Emergency Card',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Stored locally on your phone. Never shared unless SOS is triggered and consent is enabled.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AlongsideTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _bloodCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Blood Group',
                            hintText: 'Not entered',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _allergiesCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Allergies',
                            hintText: 'Not entered',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Medical Notes (optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'EMERGENCY SMS CONTACT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: AlongsideTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _contactNameCtrl,
                          decoration: const InputDecoration(labelText: 'Name'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _contactPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone (+91...)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _shareOnSos,
                    activeThumbColor: AlongsideTheme.accentAmber,
                    title: const Text(
                      'Include medical details in SOS',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    onChanged: (v) => setState(() => _shareOnSos = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _showOnLockScreen,
                    activeThumbColor: AlongsideTheme.accentAmber,
                    title: const Text(
                      'Allow lock-screen quick view',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    onChanged: (v) => setState(() => _showOnLockScreen = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: _save,
                      child: const Text('Save Emergency Card'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
