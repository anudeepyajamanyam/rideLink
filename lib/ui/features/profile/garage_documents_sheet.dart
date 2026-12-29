import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../data/services/garage_document_picker.dart';
import '../../../data/services/garage_repository.dart';
import '../../../domain/models/garage_item.dart';
import '../../core/theme.dart';

/// Full Add/Edit/Delete manager for Documents (RC/Insurance/PUC/DL),
/// Service Reminders, and Fuel Logs (encrypted on-device via Keystore).
class GarageDocumentsSheet extends StatefulWidget {
  const GarageDocumentsSheet({
    super.key,
    required this.repository,
    this.documentPicker,
  });

  final GarageRepository repository;
  final GarageDocumentPickerService? documentPicker;

  @override
  State<GarageDocumentsSheet> createState() => _GarageDocumentsSheetState();
}

class _GarageDocumentsSheetState extends State<GarageDocumentsSheet> {
  final _uuid = const Uuid();
  late final GarageDocumentPickerService _picker =
      widget.documentPicker ?? GarageDocumentPickerService();
  final _dateFmt = DateFormat('dd MMM yyyy');

  Future<void> _showAddDocumentDialog() async {
    var kind = DocumentKind.rc;
    final refCtrl = TextEditingController();
    var expiresAt = DateTime.now().add(const Duration(days: 365));
    String? attachedName;
    final docId = _uuid.v4();
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Document'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<DocumentKind>(
                  initialValue: kind,
                  decoration: const InputDecoration(labelText: 'Document Type'),
                  items: DocumentKind.values
                      .map((k) => DropdownMenuItem(value: k, child: Text(k.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => kind = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Document / Policy Number',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: expiresAt,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2045),
                    );
                    if (picked != null) setDlg(() => expiresAt = picked);
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text('Expires: ${_dateFmt.format(expiresAt)}'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () async {
                    final file = await _picker.pickAndEncryptDocument(docId: docId);
                    if (file != null) setDlg(() => attachedName = file.fileName);
                  },
                  icon: const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(
                    attachedName != null
                        ? 'Attached: $attachedName'
                        : 'Attach encrypted photo/PDF (optional)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (refCtrl.text.trim().isEmpty) {
                  setDlg(() => err = 'Enter the document/policy number.');
                  return;
                }
                widget.repository.addDocument(
                  BikeDocument(
                    id: docId,
                    kind: kind,
                    referenceNumber: refCtrl.text.trim(),
                    expiresAt: expiresAt,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    refCtrl.dispose();
  }

  Future<void> _showAddReminderDialog() async {
    final titleCtrl = TextEditingController();
    final kmCtrl = TextEditingController();
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Service Reminder'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Task (e.g. Oil Change)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: kmCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Due at odometer (km)'),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final km = int.tryParse(kmCtrl.text.trim());
                if (titleCtrl.text.trim().isEmpty || km == null || km <= 0) {
                  setDlg(() => err = 'Enter a task name and valid km reading.');
                  return;
                }
                final repo = widget.repository;
                if (repo is EncryptedGarageRepository) {
                  repo.addReminder(
                    ServiceReminder(
                      id: _uuid.v4(),
                      title: titleCtrl.text.trim(),
                      dueKm: km,
                    ),
                  );
                }
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    kmCtrl.dispose();
  }

  Future<void> _showAddFuelLogDialog() async {
    final odoCtrl = TextEditingController();
    final litersCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Fuel Log'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: odoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Odometer (km)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: litersCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Fuel (liters)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: costCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Total Cost (₹)'),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final odo = double.tryParse(odoCtrl.text.trim());
                final liters = double.tryParse(litersCtrl.text.trim());
                final cost = double.tryParse(costCtrl.text.trim());
                if (odo == null || liters == null || cost == null || odo <= 0 || liters <= 0 || cost <= 0) {
                  setDlg(() => err = 'Enter valid positive numbers.');
                  return;
                }
                final repo = widget.repository;
                if (repo is EncryptedGarageRepository) {
                  repo.addFuelLog(
                    FuelLogEntry(
                      id: _uuid.v4(),
                      date: DateTime.now(),
                      odometerKm: odo,
                      liters: liters,
                      costInr: cost,
                    ),
                  );
                }
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    odoCtrl.dispose();
    litersCtrl.dispose();
    costCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final fuelLogs = repo is EncryptedGarageRepository
            ? repo.fuelLogs
            : const <FuelLogEntry>[];
        final avgMileage = GarageExpiryChecker.computeAverageMileageKmPerL(fuelLogs);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Documents & Service Vault',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const Text(
                    'Stored encrypted on your device using Android Keystore.',
                    style: TextStyle(fontSize: 12, color: AlongsideTheme.slate),
                  ),
                  const SizedBox(height: 14),

                  // Documents
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'DOCUMENTS',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                        onPressed: _showAddDocumentDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Document'),
                      ),
                    ],
                  ),
                  if (repo.documents.isEmpty)
                    const Text(
                      'No documents saved yet (RC, Insurance, PUC, DL).',
                      style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
                    )
                  else
                    ...repo.documents.map(
                      (d) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${d.kind.label}: ${d.referenceNumber}',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                        subtitle: Text(
                          'Expires ${_dateFmt.format(d.expiresAt)}'
                          '${d.isExpiringSoon() ? ' · Expiring soon!' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: d.isExpiringSoon()
                                ? const Color(0xFFB91C1C)
                                : AlongsideTheme.slate,
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete document',
                          onPressed: () async {
                            await _picker.deleteEncryptedDocument(d.id);
                            if (repo is EncryptedGarageRepository) {
                              repo.deleteDocument(d.id);
                            }
                          },
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB91C1C)),
                        ),
                      ),
                    ),

                  const Divider(height: 24),

                  // Service Reminders
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'SERVICE REMINDERS',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (repo is EncryptedGarageRepository)
                        TextButton.icon(
                          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: _showAddReminderDialog,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Reminder'),
                        ),
                    ],
                  ),
                  if (repo.reminders.isEmpty)
                    const Text(
                      'No service reminders added yet.',
                      style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
                    )
                  else
                    ...repo.reminders.map(
                      (r) => CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: r.completed,
                        onChanged: (_) => repo.toggleReminder(r.id),
                        title: Text(r.title),
                        subtitle: Text('Due at ${r.dueKm} km'),
                        secondary: repo is EncryptedGarageRepository
                            ? IconButton(
                                tooltip: 'Delete reminder',
                                onPressed: () => repo.deleteReminder(r.id),
                                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB91C1C)),
                              )
                            : null,
                      ),
                    ),

                  if (repo is EncryptedGarageRepository) ...[
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            avgMileage > 0
                                ? 'FUEL LOGS · AVG ${avgMileage.toStringAsFixed(1)} km/L'
                                : 'FUEL LOGS',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: _showAddFuelLogDialog,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Fuel'),
                        ),
                      ],
                    ),
                    if (fuelLogs.isEmpty)
                      const Text(
                        'Log 2+ fill-ups to calculate average mileage.',
                        style: TextStyle(fontSize: 12.5, color: AlongsideTheme.slate),
                      )
                    else
                      ...fuelLogs.map(
                        (f) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${f.odometerKm.toStringAsFixed(0)} km · ${f.liters.toStringAsFixed(1)} L (₹${f.costInr.toStringAsFixed(0)})',
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(_dateFmt.format(f.date), style: const TextStyle(fontSize: 11.5)),
                          trailing: IconButton(
                            tooltip: 'Delete fuel log',
                            onPressed: () => repo.deleteFuelLog(f.id),
                            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB91C1C)),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
