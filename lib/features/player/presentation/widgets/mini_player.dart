import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../pages/full_player_page.dart';
import '../providers/player_provider.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(
      playerControllerProvider.select((s) => s.currentSong),
    );
    if (song == null) return const SizedBox.shrink();

    final isPlaying = ref.watch(
      playerControllerProvider.select((s) => s.isPlaying),
    );
    final isLoadingTrack = ref.watch(
      playerControllerProvider.select((s) => s.isLoadingTrack),
    );
    final dominantColor = ref.watch(
      playerControllerProvider.select((s) => s.dominantColor),
    );
    final duration = ref.watch(
      playerControllerProvider.select((s) => s.duration),
    );

    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final isFavorite = favoriteIds.contains(song.id);

    final backgroundColor = Color.lerp(
      dominantColor,
      AppColors.surfaceElevated,
      0.55,
    )!;
    final primary = Theme.of(context).colorScheme.primary;

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        height: 58,
        child: Material(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => FullPlayerPage.open(context),
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        SongArtwork(
                          songId: song.id,
                          imageUrl: song.thumbnailUrl,
                          size: 40,
                          borderRadius: 4,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11.5,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (song.isLocal)
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: isFavorite
                                  ? primary
                                  : AppColors.textPrimary,
                              size: 20,
                            ),
                            onPressed: () {
                              ref
                                  .read(favoriteIdsProvider.notifier)
                                  .toggleFavorite(song.id);
                            },
                          ),
                        if (isLoadingTrack)
                          SizedBox(
                            width: 38,
                            height: 38,
                            child: Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: primary,
                                ),
                              ),
                            ),
                          )
                        else
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 38,
                              minHeight: 38,
                            ),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: AppColors.textPrimary,
                              size: 26,
                            ),
                            onPressed: () {
                              ref
                                  .read(playerControllerProvider.notifier)
                                  .togglePlayPause();
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: _MiniPlayerProgressBar(
                    duration: duration,
                    isLoading: isLoadingTrack,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniPlayerProgressBar extends ConsumerWidget {
  const _MiniPlayerProgressBar({
    required this.duration,
    required this.isLoading,
  });

  final Duration duration;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;

    if (isLoading) {
      return LinearProgressIndicator(
        minHeight: 2,
        backgroundColor: Colors.white12,
        valueColor: AlwaysStoppedAnimation<Color>(primary),
      );
    }

    final position = ref.watch(playerPositionStreamProvider).value ??
        Duration.zero;
    final durationMs = duration.inMilliseconds;
    final progress = durationMs > 0
        ? (position.inMilliseconds / durationMs).clamp(0.0, 1.0)
        : 0.0;

    return LinearProgressIndicator(
      value: progress,
      minHeight: 2,
      backgroundColor: Colors.white12,
      valueColor: AlwaysStoppedAnimation<Color>(primary),
    );
  }
}
