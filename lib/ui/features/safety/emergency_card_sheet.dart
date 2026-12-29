import 'package:flutter/material.dart';
import '../../../data/services/emergency_card_repository.dart';
import '../../../data/services/silent_sos_audio_service.dart';
import '../../../domain/models/emergency_card.dart';
import '../../core/theme.dart';

class EmergencyCardSheet extends StatefulWidget {
  const EmergencyCardSheet({
    super.key,
    required this.repository,
    this.enableSilentSosAudio = false,
    this.silentSosAudioService,
  });

  final EmergencyCardRepository repository;
  final bool enableSilentSosAudio;
  final SilentSosAudioService? silentSosAudioService;

  @override
  State<EmergencyCardSheet> createState() => _EmergencyCardSheetState();
}

class _EmergencyCardSheetState extends State<EmergencyCardSheet> {
  final _nameCtrl = TextEditingController();
  final _bloodCtrl = TextEditingController();
  final _allergiesCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late final SilentSosAudioService _audioService =
      widget.silentSosAudioService ?? AndroidSilentSosAudioService();

  final List<EmergencyContact> _contacts = [];
  List<SilentSosRecording> _recordings = const [];
  bool _shareOnSos = true;
  bool _recordSilentAudioOnSos = false;
  bool _showOnLockScreen = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final card = await widget.repository.loadCard();
    List<SilentSosRecording> clips = const [];
    if (widget.enableSilentSosAudio) {
      clips = await _audioService.listRecordings();
    }
    if (!mounted) return;
    _nameCtrl.text = card.fullName;
    _bloodCtrl.text = card.bloodGroup;
    _allergiesCtrl.text = card.allergies;
    _notesCtrl.text = card.medicalNotes;
    setState(() {
      _contacts
        ..clear()
        ..addAll(card.contacts);
      _recordings = clips;
      _shareOnSos = card.shareOnSos;
      _recordSilentAudioOnSos = card.recordSilentAudioOnSos;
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
    super.dispose();
  }

  Future<void> _editContact({int? index}) async {
    final existing = index == null ? null : _contacts[index];
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final relCtrl = TextEditingController(text: existing?.relation ?? 'Family');
    String? errorText;

    final saved = await showDialog<EmergencyContact>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Emergency Contact' : 'Edit Contact'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone (+91...)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (for SOS relay, optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: relCtrl,
                  decoration: const InputDecoration(labelText: 'Relation'),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorText!,
                    style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12.5),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final phone = phoneCtrl.text.trim();
                final email = emailCtrl.text.trim();
                if (phone.isEmpty && email.isEmpty) {
                  setDialogState(() => errorText = 'Enter a phone number or email.');
                  return;
                }
                if (email.isNotEmpty && (!email.contains('@') || !email.contains('.'))) {
                  setDialogState(() => errorText = 'Enter a valid email address.');
                  return;
                }
                Navigator.pop(
                  ctx,
                  EmergencyContact(
                    name: nameCtrl.text.trim().isEmpty
                        ? 'Emergency Contact'
                        : nameCtrl.text.trim(),
                    phone: phone,
                    email: email,
                    relation: relCtrl.text.trim().isEmpty
                        ? 'Family'
                        : relCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    relCtrl.dispose();

    if (saved == null || !mounted) return;
    setState(() {
      if (index == null) {
        _contacts.add(saved);
      } else {
        _contacts[index] = saved;
      }
    });
  }

  Future<void> _deleteRecording(SilentSosRecording clip) async {
    final ok = await _audioService.deleteRecording(clip.path);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _recordings = _recordings.where((r) => r.path != clip.path).toList();
      });
    }
  }

  Future<void> _save() async {
    await widget.repository.saveCard(
      EmergencyCard(
        fullName: _nameCtrl.text.trim(),
        bloodGroup: _bloodCtrl.text.trim(),
        allergies: _allergiesCtrl.text.trim(),
        medicalNotes: _notesCtrl.text.trim(),
        contacts: List<EmergencyContact>.from(_contacts),
        shareOnSos: _shareOnSos,
        recordSilentAudioOnSos: _recordSilentAudioOnSos,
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
                    'Stored encrypted on your phone. Shared only when SOS is triggered and consent is enabled.',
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'EMERGENCY CONTACTS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: AlongsideTheme.textSecondary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => _editContact(),
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                        label: const Text('Add Contact'),
                      ),
                    ],
                  ),
                  if (_contacts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No emergency contacts added yet. Add one or more so SOS can reach them.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AlongsideTheme.textSecondary,
                        ),
                      ),
                    )
                  else
                    ...List.generate(_contacts.length, (i) {
                      final c = _contacts[i];
                      final sub = [
                        if (c.phone.isNotEmpty) c.phone,
                        if (c.email.isNotEmpty) c.email,
                      ].join(' · ');
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            '${c.name} (${c.relation})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(sub),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit contact',
                                onPressed: () => _editContact(index: i),
                                icon: const Icon(Icons.edit_outlined, size: 20),
                              ),
                              IconButton(
                                tooltip: 'Remove contact',
                                onPressed: () => setState(() => _contacts.removeAt(i)),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Color(0xFFB91C1C),
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 8),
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
                  if (widget.enableSilentSosAudio) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _recordSilentAudioOnSos,
                      activeThumbColor: AlongsideTheme.accentAmber,
                      title: const Text(
                        'Record ambient audio on Silent SOS (optional)',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        AndroidSilentSosAudioService.consentExplanation,
                        style: TextStyle(fontSize: 11.5),
                      ),
                      onChanged: (v) => setState(() => _recordSilentAudioOnSos = v),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'SAVED SOS AUDIO RECORDINGS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: AlongsideTheme.textSecondary,
                      ),
                    ),
                    if (_recordings.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'No saved SOS audio clips.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AlongsideTheme.textSecondary,
                          ),
                        ),
                      )
                    else
                      ..._recordings.map(
                        (clip) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.mic_none_rounded),
                          title: Text(clip.fileName, style: const TextStyle(fontSize: 13)),
                          subtitle: Text(
                            '${(clip.sizeBytes / 1024).toStringAsFixed(1)} KB · ${clip.modifiedAt.toLocal()}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete recording',
                            onPressed: () => _deleteRecording(clip),
                            icon: const Icon(
                              Icons.delete_forever_rounded,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ),
                  ],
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
                        minimumSize: const Size.fromHeight(52),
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
