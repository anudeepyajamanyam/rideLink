import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class OfflineMapRegion {
  const OfflineMapRegion({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.sizeMb,
    required this.pmtilesUrl,
    this.isDownloaded = false,
    this.downloadProgress = 0.0,
    this.localPath,
  });

  final String id;
  final String name;
  final String subtitle;
  final double sizeMb;
  final String pmtilesUrl;
  final bool isDownloaded;
  final double downloadProgress;
  final String? localPath;

  OfflineMapRegion copyWith({
    bool? isDownloaded,
    double? downloadProgress,
    String? localPath,
  }) {
    return OfflineMapRegion(
      id: id,
      name: name,
      subtitle: subtitle,
      sizeMb: sizeMb,
      pmtilesUrl: pmtilesUrl,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      localPath: localPath ?? this.localPath,
    );
  }
}

abstract class OfflineMapService {
  Future<List<OfflineMapRegion>> listRegions();
  Stream<double> downloadRegion(OfflineMapRegion region);
  Future<void> deleteRegion(String regionId);
}

/// Downloads Protomaps PMTiles regions once per region from Cloudflare R2
/// (zero egress fees) and caches them locally.
class R2OfflineMapService implements OfflineMapService {
  R2OfflineMapService({
    required this.baseR2Url,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseR2Url;
  final http.Client _client;

  List<OfflineMapRegion> _catalog() => [
        OfflineMapRegion(
          id: 'nandi_hills',
          name: 'Nandi Hills & Chikkaballapur',
          subtitle: 'Ghat hairpins + NH44 corridor',
          sizeMb: 18.4,
          pmtilesUrl: '$baseR2Url/nandi_hills.pmtiles',
        ),
        OfflineMapRegion(
          id: 'coorg',
          name: 'Coorg (Kodagu)',
          subtitle: 'Madikeri, Kushalnagar & Virajpet',
          sizeMb: 34.2,
          pmtilesUrl: '$baseR2Url/coorg.pmtiles',
        ),
        OfflineMapRegion(
          id: 'western_ghats',
          name: 'Western Ghats (Chikmagalur – Agumbe)',
          subtitle: 'Zero-signal rainforest passes',
          sizeMb: 46.8,
          pmtilesUrl: '$baseR2Url/western_ghats.pmtiles',
        ),
      ];

  Future<File> _fileFor(String regionId) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/offline_maps/$regionId.pmtiles');
  }

  @override
  Future<List<OfflineMapRegion>> listRegions() async {
    final base = _catalog();
    final out = <OfflineMapRegion>[];
    for (final r in base) {
      try {
        final f = await _fileFor(r.id);
        final exists = await f.exists();
        out.add(
          r.copyWith(
            isDownloaded: exists,
            downloadProgress: exists ? 1.0 : 0.0,
            localPath: exists ? f.path : null,
          ),
        );
      } catch (_) {
        out.add(r);
      }
    }
    return out;
  }

  @override
  Stream<double> downloadRegion(OfflineMapRegion region) async* {
    final f = await _fileFor(region.id);
    if (await f.exists()) {
      yield 1.0;
      return;
    }
    await f.parent.create(recursive: true);

    final req = http.Request('GET', Uri.parse(region.pmtilesUrl));
    final resp = await _client.send(req).timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      throw HttpException(
        'Offline map download failed (HTTP ${resp.statusCode}).',
        uri: Uri.parse(region.pmtilesUrl),
      );
    }
    final rawTotal = resp.contentLength ?? (region.sizeMb * 1024 * 1024).round();
    final total = rawTotal > 0 ? rawTotal : 1;
    var received = 0;
    final tmpFile = File('${f.path}.tmp');
    final sink = tmpFile.openWrite();
    var completed = false;
    try {
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        received += chunk.length;
        yield (received / total).clamp(0.0, 0.99);
      }
      await sink.flush();
      await sink.close();
      if (received == 0) {
        throw const HttpException('Downloaded offline map file was empty.');
      }
      await tmpFile.rename(f.path);
      completed = true;
      yield 1.0;
    } finally {
      if (!completed) {
        try {
          await sink.close();
        } catch (_) {}
        try {
          if (await tmpFile.exists()) await tmpFile.delete();
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> deleteRegion(String regionId) async {
    final f = await _fileFor(regionId);
    if (await f.exists()) {
      await f.delete();
    }
  }
}

class DemoOfflineMapService implements OfflineMapService {
  final List<OfflineMapRegion> _regions = [
    const OfflineMapRegion(
      id: 'nandi_hills',
      name: 'Nandi Hills & Chikkaballapur',
      subtitle: 'Ghat hairpins + NH44 corridor',
      sizeMb: 18.4,
      pmtilesUrl: 'https://maps.alongside.app/nandi_hills.pmtiles',
      isDownloaded: true,
      downloadProgress: 1.0,
    ),
    const OfflineMapRegion(
      id: 'coorg',
      name: 'Coorg (Kodagu)',
      subtitle: 'Madikeri, Kushalnagar & Virajpet',
      sizeMb: 34.2,
      pmtilesUrl: 'https://maps.alongside.app/coorg.pmtiles',
    ),
    const OfflineMapRegion(
      id: 'western_ghats',
      name: 'Western Ghats (Chikmagalur – Agumbe)',
      subtitle: 'Zero-signal rainforest passes',
      sizeMb: 46.8,
      pmtilesUrl: 'https://maps.alongside.app/western_ghats.pmtiles',
    ),
  ];

  @override
  Future<List<OfflineMapRegion>> listRegions() async =>
      List.unmodifiable(_regions);

  @override
  Stream<double> downloadRegion(OfflineMapRegion region) async* {
    for (var p = 0.25; p <= 1.0; p += 0.25) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      yield p;
    }
    final idx = _regions.indexWhere((r) => r.id == region.id);
    if (idx != -1) {
      _regions[idx] = _regions[idx].copyWith(
        isDownloaded: true,
        downloadProgress: 1.0,
      );
    }
  }

  @override
  Future<void> deleteRegion(String regionId) async {
    final idx = _regions.indexWhere((r) => r.id == regionId);
    if (idx != -1) {
      _regions[idx] = _regions[idx].copyWith(
        isDownloaded: false,
        downloadProgress: 0.0,
      );
    }
  }
}
