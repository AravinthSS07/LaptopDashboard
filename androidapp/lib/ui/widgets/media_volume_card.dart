import 'package:flutter/material.dart';

import '../../models/media_model.dart';
import '../../models/volume_model.dart';
import '../../theme/tonal_theme.dart';

class MediaVolumeCard extends StatelessWidget {
  final MediaModel media;
  final VolumeModel volume;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final ValueChanged<int> onStepVolume;
  final VoidCallback onToggleMute;
  final bool isLandscape;

  const MediaVolumeCard({
    super.key,
    required this.media,
    required this.volume,
    required this.onPlayPause,
    required this.onNext,
    required this.onPrev,
    required this.onStepVolume,
    required this.onToggleMute,
    this.isLandscape = false,
  });

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final double progress = media.duration.inMilliseconds > 0
        ? (media.position.inMilliseconds / media.duration.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: EdgeInsets.all(isLandscape ? 20.0 : 14.0),
      decoration: BoxDecoration(
        color: TonalTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(TonalTheme.radiusContainer),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Track Info Row
          Row(
            children: [
              // Album Art Thumbnail / Fallback
              Container(
                width: isLandscape ? 56 : 46,
                height: isLandscape ? 56 : 46,
                decoration: BoxDecoration(
                  color: TonalTheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.music_note,
                  color: TonalTheme.primaryContainer,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),

              // Title, Artist, Source Badge
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      media.title,
                      style: const TextStyle(
                        color: TonalTheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            media.artist,
                            style: const TextStyle(
                              color: TonalTheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: TonalTheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            media.source,
                            style: const TextStyle(
                              color: TonalTheme.secondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Progress Scrubber Bar + Timers
          Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 4,
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: TonalTheme.surfaceContainerHighest,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      TonalTheme.primaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(media.position),
                    style: const TextStyle(
                      color: TonalTheme.outline,
                      fontSize: 10,
                      fontFeatures: TonalTheme.tabularFigures,
                    ),
                  ),
                  Text(
                    _formatDuration(media.duration),
                    style: const TextStyle(
                      color: TonalTheme.outline,
                      fontSize: 10,
                      fontFeatures: TonalTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Bottom Controls: Transport Buttons + Volume Stepper Pill
          LayoutBuilder(
            builder: (context, constraints) {
              final transportButtons = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.skip_previous, size: 22),
                    color: TonalTheme.onSurface,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: onPrev,
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: TonalTheme.primaryContainer,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onPlayPause,
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Icon(
                          media.isPlaying ? Icons.pause : Icons.play_arrow,
                          color: TonalTheme.onPrimaryContainer,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.skip_next, size: 22),
                    color: TonalTheme.onSurface,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: onNext,
                  ),
                ],
              );

              final volumePill = _buildVolumeStepperPill();

              if (constraints.maxWidth < 260) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: transportButtons),
                    const SizedBox(height: 8),
                    Center(child: volumePill),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  transportButtons,
                  volumePill,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeStepperPill() {
    return Container(
      decoration: BoxDecoration(
        color: TonalTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove, size: 16),
            color: TonalTheme.onSurfaceVariant,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
            onPressed: () => onStepVolume(-5),
          ),
          InkWell(
            onTap: onToggleMute,
            onLongPress: onToggleMute,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    volume.muted
                        ? Icons.volume_off
                        : volume.level > 50
                            ? Icons.volume_up
                            : volume.level > 0
                                ? Icons.volume_down
                                : Icons.volume_mute,
                    size: 15,
                    color: volume.muted ? TonalTheme.error : TonalTheme.secondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    volume.muted ? 'Muted' : '${volume.level}%',
                    style: TextStyle(
                      color: volume.muted ? TonalTheme.error : TonalTheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: TonalTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 16),
            color: TonalTheme.onSurfaceVariant,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
            onPressed: () => onStepVolume(5),
          ),
        ],
      ),
    );
  }
}
