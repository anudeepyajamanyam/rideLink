import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../view_models/intercom_view_model.dart';

class AudioSharingSheet extends StatefulWidget {
  const AudioSharingSheet({super.key, required this.viewModel});

  final IntercomViewModel viewModel;

  @override
  State<AudioSharingSheet> createState() => _AudioSharingSheetState();
}

class _AudioSharingSheetState extends State<AudioSharingSheet> {
  static const _vibes = [
    'Highway Cruise',
    'Bollywood Beats',
    'Lo-Fi Focus',
    'Synthwave',
  ];

  @override
  void initState() {
    super.initState();
    widget.viewModel.refreshMediaPlaybackState();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final audio = viewModel.audioSharingState;
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AlongsideTheme.accentAmber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.music_note_rounded,
                        color: AlongsideTheme.accentAmber,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Audio & Music Sharing',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AlongsideTheme.textPrimary,
                            ),
                          ),
                          Text(
                            audio.isCurrentlyDucked
                                ? 'Ducking music to ${audio.duckPercent}% while talking'
                                : audio.multitaskingEnabled
                                    ? 'Keep music playing during intercom'
                                    : 'Voice-only mode (music pauses on talk)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AlongsideTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (audio.isCurrentlyDucked)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.accentGreen.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'DUCKING',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AlongsideTheme.accentGreen,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Glove Media Controls Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AlongsideTheme.cardDark,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AlongsideTheme.softShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            audio.isMusicActive
                                ? Icons.graphic_eq_rounded
                                : Icons.headphones_rounded,
                            size: 18,
                            color: audio.isMusicActive
                                ? AlongsideTheme.accentGreen
                                : AlongsideTheme.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              audio.isMusicActive
                                  ? 'Media playing on headset'
                                  : 'Control Spotify / YT Music / Audio',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AlongsideTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _GloveMediaButton(
                            icon: Icons.skip_previous_rounded,
                            label: 'Prev',
                            onTap: () =>
                                viewModel.sendMusicMediaAction('previous'),
                          ),
                          _GloveMediaButton(
                            icon: audio.isMusicActive
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            label: audio.isMusicActive ? 'Pause' : 'Play',
                            primary: true,
                            onTap: () =>
                                viewModel.sendMusicMediaAction('play_pause'),
                          ),
                          _GloveMediaButton(
                            icon: Icons.skip_next_rounded,
                            label: 'Next',
                            onTap: () => viewModel.sendMusicMediaAction('next'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: audio.multitaskingEnabled,
                  onChanged: viewModel.setAudioMultitasking,
                  title: const Text(
                    'Talk + Music Multitasking',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: const Text(
                    'Keep music or navigation audio playing while talking on intercom.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: audio.autoDuckEnabled,
                  onChanged: audio.multitaskingEnabled
                      ? (v) => viewModel.setAutoDuckMusic(v)
                      : null,
                  title: const Text(
                    'Auto-Duck Music on Voice',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    'Lower music to ${audio.duckPercent}% when anyone speaks, then restore.',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                if (audio.multitaskingEnabled && audio.autoDuckEnabled)
                  Row(
                    children: [
                      const Text(
                        'Duck level',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AlongsideTheme.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: audio.duckPercent.toDouble(),
                          min: 10,
                          max: 60,
                          divisions: 10,
                          label: '${audio.duckPercent}%',
                          onChanged: (v) => viewModel.setAutoDuckMusic(
                            true,
                            duckPercent: v.round(),
                          ),
                        ),
                      ),
                      Text(
                        '${audio.duckPercent}%',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                const Divider(height: 20),

                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: audio.shareWithPack,
                  onChanged: (v) => viewModel.togglePackAudioSharing(v),
                  title: const Text(
                    'Share Audio with Pack (DJ Mode)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    viewModel.group != null
                        ? 'Notify ${viewModel.group!.name} riders & share your ride mix.'
                        : 'Create or join a ride room to broadcast your audio share.',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                if (audio.shareWithPack) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _vibes.map((vibe) {
                      final selected = audio.sharedVibeLabel == vibe;
                      return ChoiceChip(
                        label: Text(vibe),
                        selected: selected,
                        onSelected: (_) => viewModel.togglePackAudioSharing(
                          true,
                          vibeLabel: vibe,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GloveMediaButton extends StatelessWidget {
  const _GloveMediaButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        width: primary ? 86 : 68,
        height: 56,
        decoration: BoxDecoration(
          color: primary
              ? AlongsideTheme.accentAmber
              : AlongsideTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 24,
              color: primary ? Colors.white : AlongsideTheme.textPrimary,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : AlongsideTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
