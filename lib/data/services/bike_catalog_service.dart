import 'dart:convert';
import 'package:http/http.dart' as http;

abstract class BikeCatalogService {
  List<String> get popularMakes;
  Future<List<String>> fetchModelsForMake(String make);
  Future<String?> fetchBikeImageUrl(String make, String model);
}

/// Uses free, open-source NHTSA vPIC API for motorcycle models and
/// Wikipedia / Wikimedia REST API for motorcycle photos, with a rich
/// offline Indian + global bike catalog fallback.
class OpenSourceBikeCatalogService implements BikeCatalogService {
  OpenSourceBikeCatalogService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  final Map<String, List<String>> _modelCache = {};

  static const Map<String, List<String>> _curatedIndiaModels = {
    'Royal Enfield': [
      'Himalayan 450',
      'Classic 350',
      'Hunter 350',
      'Meteor 350',
      'Interceptor 650',
      'Continental GT 650',
      'Super Meteor 650',
      'Guerrilla 450',
    ],
    'KTM': [
      '390 Adventure',
      '250 Adventure',
      'Duke 390',
      'Duke 250',
      'RC 390',
    ],
    'Triumph': [
      'Tiger 900',
      'Tiger 660 Sport',
      'Scrambler 400 X',
      'Speed 400',
      'Street Triple 765',
      'Trident 660',
    ],
    'BMW': [
      'G 310 GS',
      'F 850 GS',
      'F 900 GS',
      'R 1300 GS',
      'S 1000 RR',
    ],
    'Bajaj': [
      'Dominar 400',
      'Dominar 250',
      'Pulsar NS400Z',
      'Pulsar RS200',
    ],
    'TVS': [
      'Apache RR 310',
      'Apache RTR 310',
      'Apache RTR 200 4V',
      'Ronin',
    ],
    'Honda': [
      'CB350',
      'CB350RS',
      'NX500',
      'Transalp XL750',
      'Africa Twin',
    ],
    'Yamaha': [
      'R15 V4',
      'MT-15',
      'MT-03',
      'R3',
      'Tenere 700',
    ],
    'Kawasaki': [
      'Ninja 300',
      'Ninja 650',
      'Versys 650',
      'Z900',
      'KLX 230',
    ],
    'Suzuki': [
      'V-Strom SX 250',
      'V-Strom 650XT',
      'V-Strom 800DE',
      'Gixxer SF 250',
    ],
  };

  @override
  List<String> get popularMakes => _curatedIndiaModels.keys.toList();

  @override
  Future<List<String>> fetchModelsForMake(String make) async {
    final cleanMake = make.trim();
    if (cleanMake.isEmpty) return const [];

    final cached = _modelCache[cleanMake.toLowerCase()];
    if (cached != null) return cached;

    final local = _curatedIndiaModels[cleanMake] ?? const <String>[];
    final combined = <String>{...local};

    try {
      final uri = Uri.parse(
        'https://vpic.nhtsa.dot.gov/api/vehicles/GetModelsForMakeYear/make/${Uri.encodeComponent(cleanMake)}/vehicleType/motorcycle?format=json',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = data['Results'] as List? ?? const [];
        for (final item in results.take(30)) {
          final modelName = (item['Model_Name'] as String? ?? '').trim();
          if (modelName.isNotEmpty) combined.add(modelName);
        }
      }
    } catch (_) {
      // Offline / timeout gracefully falls back to curated catalog.
    }

    final list = combined.toList();
    _modelCache[cleanMake.toLowerCase()] = list;
    return list;
  }

  @override
  Future<String?> fetchBikeImageUrl(String make, String model) async {
    final candidates = [
      '${make.trim()} ${model.trim()}'.trim(),
      model.trim(),
    ];

    for (final query in candidates) {
      if (query.isEmpty) continue;
      try {
        final slug = Uri.encodeComponent(query.replaceAll(' ', '_'));
        final uri = Uri.parse(
          'https://en.wikipedia.org/api/rest_v1/page/summary/$slug',
        );
        final resp = await _client.get(
          uri,
          headers: const {'User-Agent': 'Alongside/1.0 (https://alongside.app)'},
        ).timeout(const Duration(seconds: 4));

        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final thumb = data['thumbnail']?['source'] as String?;
          if (thumb != null && thumb.isNotEmpty) return thumb;
        }
      } catch (_) {}
    }
    return null;
  }

  void close() => _client.close();
}

class DemoBikeCatalogService implements BikeCatalogService {
  @override
  List<String> get popularMakes => const ['Royal Enfield', 'Triumph', 'KTM'];

  @override
  Future<List<String>> fetchModelsForMake(String make) async {
    return switch (make) {
      'Royal Enfield' => const ['Himalayan 450', 'Classic 350', 'Interceptor 650'],
      'Triumph' => const ['Tiger 900', 'Scrambler 400 X'],
      _ => const ['390 Adventure', 'Duke 390'],
    };
  }

  @override
  Future<String?> fetchBikeImageUrl(String make, String model) async {
    return 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/85/Royal_Enfield_Himalyana_DB2K5445.jpg/320px-Royal_Enfield_Himalyana_DB2K5445.jpg';
  }
}
