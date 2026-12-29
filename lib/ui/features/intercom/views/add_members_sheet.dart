import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../domain/models/rider.dart';
import '../../../core/theme.dart';
import '../view_models/intercom_view_model.dart';

class AddMembersSheet extends StatefulWidget {
  const AddMembersSheet({super.key, required this.viewModel});

  final IntercomViewModel viewModel;

  @override
  State<AddMembersSheet> createState() => _AddMembersSheetState();
}

class _AddMembersSheetState extends State<AddMembersSheet> {
  int _tabIndex = 0; // 0 = QR & Link, 1 = Quick Add Rider
  final _nameCtrl = TextEditingController();
  final _bikeCtrl = TextEditingController();
  final _intercomCtrl = TextEditingController(text: 'Sena / Cardo');
  RiderRole _role = RiderRole.member;
  String? _nameError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bikeCtrl.dispose();
    _intercomCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.viewModel.group;
    if (group == null) return const SizedBox.shrink();
    final joinUrl =
        'https://alongside-api-6n6b.onrender.com/join/${group.code}';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD5CFC4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Add Members to ${group.name}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),

              // 2-Tab Switcher
              Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AlongsideTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    _TabBtn(
                      label: 'QR & Invite Link',
                      selected: _tabIndex == 0,
                      onTap: () => setState(() => _tabIndex = 0),
                    ),
                    _TabBtn(
                      label: 'Quick Add Rider',
                      selected: _tabIndex == 1,
                      onTap: () => setState(() => _tabIndex = 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_tabIndex == 0) ...[
                Text(
                  'Room Code: ${group.code}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AlongsideTheme.accentAmber,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AlongsideTheme.hairline),
                  ),
                  child: QrImageView(
                    data: joinUrl,
                    size: 168,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  joinUrl,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AlongsideTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: group.code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Copied room code ${group.code}'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Copy Code'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.viewModel.shareCurrentAlongside();
                        },
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('Share Link'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                TextField(
                  controller: _nameCtrl,
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Rider / Pillion Name *',
                    hintText: 'e.g. Arjun or Priya',
                    errorText: _nameError,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bikeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle / Pillion (Optional)',
                    hintText: 'e.g. Himalayan 450, Car, or Pillion',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _intercomCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Headset / Audio (Optional)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<RiderRole>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Group Role'),
                  items: RiderRole.values
                      .map(
                        (r) => DropdownMenuItem(value: r, child: Text(r.label)),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _role = val);
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final name = _nameCtrl.text.trim();
                      if (name.isEmpty) {
                        setState(
                          () => _nameError = 'Please enter a traveler name.',
                        );
                        return;
                      }
                      await widget.viewModel.addMemberManually(
                        name: name,
                        bikeName: _bikeCtrl.text.trim().isEmpty
                            ? 'Pillion / Passenger'
                            : _bikeCtrl.text.trim(),
                        intercomBrand: _intercomCtrl.text.trim().isEmpty
                            ? 'Phone / Earbuds'
                            : _intercomCtrl.text.trim(),
                        role: _role,
                      );
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.person_add_rounded),
                    label: const Text('Add Traveler to Channel'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TabBtn extends StatelessWidget {
  const _TabBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AlongsideTheme.cardDark : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            boxShadow: selected ? AlongsideTheme.softShadow : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? AlongsideTheme.textPrimary
                  : AlongsideTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
