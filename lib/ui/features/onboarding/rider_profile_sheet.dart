import 'package:flutter/material.dart';
import '../../../data/services/bike_catalog_service.dart';
import '../../../domain/models/rider_profile.dart';
import '../../core/theme.dart';

class RiderProfileSheet extends StatefulWidget {
  const RiderProfileSheet({
    super.key,
    required this.initialProfile,
    required this.bikeCatalogService,
    required this.onSaved,
  });

  final RiderProfile initialProfile;
  final BikeCatalogService bikeCatalogService;
  final ValueChanged<RiderProfile> onSaved;

  @override
  State<RiderProfileSheet> createState() => _RiderProfileSheetState();
}

class _RiderProfileSheetState extends State<RiderProfileSheet> {
  late final TextEditingController _nameCtrl;
  late RiderType _riderType;
  String _selectedMake = 'Royal Enfield';
  String _selectedModel = 'Himalayan 450';
  List<String> _models = const [];
  String? _bikeImageUrl;
  bool _loadingModels = false;
  bool _loadingImage = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialProfile.name);
    _riderType = widget.initialProfile.riderType;
    if (widget.initialProfile.bikeMake.isNotEmpty) {
      _selectedMake = widget.initialProfile.bikeMake;
    }
    if (widget.initialProfile.bikeModel.isNotEmpty) {
      _selectedModel = widget.initialProfile.bikeModel;
    }
    _bikeImageUrl = widget.initialProfile.bikeImageUrl;
    _loadModels(_selectedMake, pickFirstIfMissing: true);
  }

  Future<void> _loadModels(
    String make, {
    bool pickFirstIfMissing = false,
  }) async {
    setState(() => _loadingModels = true);
    final list = await widget.bikeCatalogService.fetchModelsForMake(make);
    if (!mounted) return;
    setState(() {
      _models = list;
      _loadingModels = false;
      if (pickFirstIfMissing &&
          list.isNotEmpty &&
          !list.contains(_selectedModel)) {
        _selectedModel = list.first;
      }
    });
    _loadBikeImage(make, _selectedModel);
  }

  Future<void> _loadBikeImage(String make, String model) async {
    setState(() => _loadingImage = true);
    final url = await widget.bikeCatalogService.fetchBikeImageUrl(make, model);
    if (!mounted) return;
    setState(() {
      _bikeImageUrl = url;
      _loadingImage = false;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final makes = widget.bikeCatalogService.popularMakes;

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5CFC4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Rider & Bike Profile',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Auto-selects models via NHTSA vPIC & loads bike photos via Wikipedia.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AlongsideTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 14),

              // Bike Photo Preview
              Container(
                height: 136,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AlongsideTheme.bgDark,
                  borderRadius: BorderRadius.circular(20),
                ),
                clipBehavior: Clip.antiAlias,
                child: _loadingImage
                    ? const Center(child: CircularProgressIndicator())
                    : (_bikeImageUrl != null
                        ? Image.network(
                            _bikeImageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _bikePlaceholder(),
                          )
                        : _bikePlaceholder()),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Rider Name'),
              ),
              const SizedBox(height: 12),

              const Text(
                'WHAT TYPE OF RIDER ARE YOU?',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: AlongsideTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: RiderType.values.map((t) {
                  final selected = _riderType == t;
                  return ChoiceChip(
                    label: Text(t.label),
                    selected: selected,
                    selectedColor: AlongsideTheme.accentSoft,
                    onSelected: (_) => setState(() => _riderType = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Make dropdown
              DropdownButtonFormField<String>(
                initialValue:
                    makes.contains(_selectedMake) ? _selectedMake : makes.first,
                decoration: const InputDecoration(labelText: 'Bike Brand'),
                items: makes
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _selectedMake = val);
                  _loadModels(val, pickFirstIfMissing: true);
                },
              ),
              const SizedBox(height: 10),

              // Model dropdown (auto-populated)
              DropdownButtonFormField<String>(
                initialValue: _models.contains(_selectedModel)
                    ? _selectedModel
                    : (_models.isNotEmpty ? _models.first : null),
                decoration: InputDecoration(
                  labelText:
                      _loadingModels ? 'Loading models...' : 'Bike Model',
                ),
                items: _models
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _selectedModel = val);
                  _loadBikeImage(_selectedMake, val);
                },
              ),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () {
                    final profile = RiderProfile(
                      name: _nameCtrl.text.trim().isEmpty
                          ? 'Rider'
                          : _nameCtrl.text.trim(),
                      riderType: _riderType,
                      bikeMake: _selectedMake,
                      bikeModel: _selectedModel,
                      bikeImageUrl: _bikeImageUrl,
                    );
                    widget.onSaved(profile);
                    Navigator.pop(context);
                  },
                  child: const Text('Save Rider Profile'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bikePlaceholder() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.two_wheeler_rounded,
            size: 42,
            color: AlongsideTheme.accentAmber,
          ),
          const SizedBox(height: 4),
          Text(
            '$_selectedMake $_selectedModel',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AlongsideTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
