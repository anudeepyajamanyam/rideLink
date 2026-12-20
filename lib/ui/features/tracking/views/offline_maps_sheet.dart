import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../view_models/tracking_view_model.dart';

class OfflineMapsSheet extends StatelessWidget {
  const OfflineMapsSheet({super.key, required this.viewModel});

  final TrackingViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final regions = viewModel.offlineRegions;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                  'Offline Riding Regions',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Protomaps PMTiles hosted on Cloudflare R2. Download once per region for zero-signal ghats.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AlongsideTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: regions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final region = regions[idx];
                      final downloading = region.downloadProgress > 0 &&
                          region.downloadProgress < 1.0 &&
                          !region.isDownloaded;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.bgDark,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        region.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${region.subtitle} · ${region.sizeMb.toStringAsFixed(1)} MB',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AlongsideTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (region.isDownloaded)
                                  IconButton(
                                    tooltip: 'Delete offline map',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AlongsideTheme.accentRed,
                                    ),
                                    onPressed: () =>
                                        viewModel.deleteOfflineRegion(region.id),
                                  )
                                else
                                  FilledButton(
                                    onPressed: downloading
                                        ? null
                                        : () => viewModel
                                            .downloadOfflineRegion(region),
                                    child: Text(
                                      downloading
                                          ? '${(region.downloadProgress * 100).round()}%'
                                          : 'Download',
                                    ),
                                  ),
                              ],
                            ),
                            if (downloading) ...[
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: region.downloadProgress,
                                color: AlongsideTheme.accentAmber,
                                backgroundColor: AlongsideTheme.surfaceElevated,
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
