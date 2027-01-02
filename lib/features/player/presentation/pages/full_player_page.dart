import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../online/presentation/widgets/youtube_download_button.dart';
import '../../domain/entities/player_state_entity.dart';
import '../providers/player_provider.dart';
import '../providers/sleep_timer_provider.dart';
import '../widgets/periodic_marquee_text.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/song_options_sheet.dart';

class FullPlayerPage extends ConsumerWidget {
  const FullPlayerPage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const FullPlayerPage(),
        transitionsBuilder: (_, animation, _, child) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ));
          return SlideTransition(position: slide, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final playerState = ref.watch(playerControllerProvider);
    final song = playerState.currentSong;

    if (song == null) {
      return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.background,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: const Center(
          child: Text('No hay ninguna canción en reproducción'),
        ),
      );
    }

    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final isFavorite = favoriteIds.contains(song.id);

    final topGradientColor = Color.lerp(
      playerState.dominantColor,
      Colors.black,
      0.15,
    )!;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.55, 1.0],
            colors: [
              topGradientColor,
              AppColors.background.withValues(alpha: 0.92),
              AppColors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, viewportConstraints) {
              final artSize = math
                  .min(
                    viewportConstraints.maxWidth - 48,
                    viewportConstraints.maxHeight * 0.42,
                  )
                  .clamp(150.0, 340.0);

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0.0, viewportConstraints.maxHeight - 16),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                        // Top bar
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 32,
                                color: AppColors.textPrimary,
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    song.isLocal
                                        ? 'TU DISPOSITIVO'
                                        : 'YOUTUBE',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      letterSpacing: 1.1,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Blue Up',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!song.isLocal)
                              YoutubeDownloadButton(
                                song: song,
                                iconColor: AppColors.textPrimary,
                              ),
                            const _SleepTimerActionButton(),
                            IconButton(
                              icon: const Icon(
                                Icons.more_vert,
                                color: AppColors.textPrimary,
                              ),
                              onPressed: () => showSongOptionsSheet(
                                context,
                                ref,
                                song,
                                playlistId: playerState.sourcePlaylistId,
                              ),
                              tooltip: 'Más opciones',
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Album artwork
                        Hero(
                          tag: 'player_artwork_${song.id}',
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 28,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: SongArtwork(
                              songId: song.id,
                              imageUrl: song.thumbnailUrl,
                              size: artSize,
                              borderRadius: 12,
                              artworkQuality: 600,
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [

                // Title, artist, favorite
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PeriodicMarqueeText(
                            key: ValueKey('title_${song.id}_${song.title}'),
                            text: song.title,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (song.isLocal)
                      IconButton(
                        icon: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFavorite
                              ? primary
                              : AppColors.textPrimary,
                          size: 28,
                        ),
                        onPressed: () {
                          ref
                              .read(favoriteIdsProvider.notifier)
                              .toggleFavorite(song.id);
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                // Progress slider (isolated to avoid rebuilding the whole page)
                RepaintBoundary(
                  child: _FullPlayerProgressSlider(
                    duration: playerState.duration,
                  ),
                ),

                const SizedBox(height: 16),

                // Playback controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.shuffle_rounded,
                        color: playerState.isShuffleEnabled
                            ? primary
                            : AppColors.textSecondary,
                        size: 26,
                      ),
                      onPressed: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .toggleShuffle();
                      },
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.skip_previous_rounded,
                        color: AppColors.textPrimary,
                        size: 38,
                      ),
                      onPressed: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .skipToPrevious();
                      },
                    ),
                    GestureDetector(
                      onTap: playerState.isLoadingTrack
                          ? null
                          : () {
                              ref
                                  .read(playerControllerProvider.notifier)
                                  .togglePlayPause();
                            },
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: AppColors.textPrimary,
                          shape: BoxShape.circle,
                        ),
                        child: playerState.isLoadingTrack
                            ? const Center(
                                child: SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Colors.black,
                                  ),
                                ),
                              )
                            : Icon(
                                playerState.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.black,
                                size: 38,
                              ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.skip_next_rounded,
                        color: AppColors.textPrimary,
                        size: 38,
                      ),
                      onPressed: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .skipToNext();
                      },
                    ),
                    IconButton(
                      icon: Icon(
                        playerState.repeatMode == RepeatModeOption.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        color: playerState.repeatMode == RepeatModeOption.off
                            ? AppColors.textSecondary
                            : primary,
                        size: 26,
                      ),
                      onPressed: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .cycleRepeatMode();
                      },
                    ),
                  ],
                ),

                            const SizedBox(height: 16),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
            },
          ),
        ),
      ),
    );
  }
}

class _FullPlayerProgressSlider extends ConsumerStatefulWidget {
  const _FullPlayerProgressSlider({required this.duration});

  final Duration duration;

  @override
  ConsumerState<_FullPlayerProgressSlider> createState() =>
      _FullPlayerProgressSliderState();
}

class _FullPlayerProgressSliderState
    extends ConsumerState<_FullPlayerProgressSlider> {
  double? _dragValueMs;

  @override
  Widget build(BuildContext context) {
    final position = ref.watch(playerPositionStreamProvider).value ??
        Duration.zero;
    final totalMs = widget.duration.inMilliseconds.toDouble();
    final maxMs = totalMs > 0 ? totalMs : 1.0;
    final currentMs =
        (_dragValueMs ?? position.inMilliseconds.toDouble()).clamp(0.0, maxMs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: AppColors.textPrimary,
            inactiveTrackColor: Colors.white24,
            thumbColor: AppColors.textPrimary,
          ),
          child: Slider(
            min: 0,
            max: maxMs,
            value: currentMs,
            onChanged: (value) {
              setState(() => _dragValueMs = value);
            },
            onChangeEnd: (value) async {
              setState(() => _dragValueMs = null);
              await ref
                  .read(playerControllerProvider.notifier)
                  .seek(Duration(milliseconds: value.round()));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DurationFormatter.formatMilliseconds(currentMs.round()),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                DurationFormatter.formatMilliseconds(totalMs.round()),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SleepTimerActionButton extends ConsumerWidget {
  const _SleepTimerActionButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final timerState = ref.watch(sleepTimerProvider);

    if (!timerState.isActive) {
      return IconButton(
        icon: const Icon(
          Icons.bedtime_outlined,
          color: AppColors.textPrimary,
        ),
        tooltip: 'Temporizador de apagado',
        onPressed: () => showSleepTimerSheet(context),
      );
    }

    final badgeText = timerState.stopAtEndOfTrack
        ? 'Fin'
        : timerState.formattedRemaining;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => showSleepTimerSheet(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bedtime_rounded,
              color: primary,
              size: 20,
            ),
            const SizedBox(width: 4),
            Text(
              badgeText,
              style: TextStyle(
                color: primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
