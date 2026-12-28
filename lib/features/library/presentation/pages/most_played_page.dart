import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../songs/presentation/widgets/delete_song_dialog.dart';
import '../../../songs/presentation/widgets/edit_song_info_dialog.dart';
import '../../../songs/presentation/widgets/song_tile.dart';
import '../providers/library_provider.dart';
import '../widgets/add_to_playlist_sheet.dart';

class MostPlayedPage extends ConsumerWidget {
  const MostPlayedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rankedSongs = ref.watch(mostPlayedSongsProvider);
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );

    final songs = rankedSongs.map((e) => e.song).toList();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Más escuchadas'),
        actions: [
          if (songs.isNotEmpty)
            IconButton(
              icon: const Icon(
                Icons.play_circle_fill_rounded,
                color: AppColors.primary,
                size: 32,
              ),
              onPressed: () {
                ref.read(playerControllerProvider.notifier).playQueue(songs, 0);
              },
              tooltip: 'Reproducir ranking',
            ),
        ],
      ),
      body: rankedSongs.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.trending_up_rounded,
                      size: 56,
                      color: AppColors.textMuted,
                    ),
                    SizedBox(height: 14),
                    Text(
                      'Tu ranking está vacío',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Escucha canciones por más de 15 segundos para armar automáticamente tu lista de más escuchadas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemExtent: 72,
              itemCount: rankedSongs.length,
              itemBuilder: (context, index) {
                final entry = rankedSongs[index];
                final song = entry.song;
                return Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${index + 1}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: index < 3
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SongTile(
                        song: song,
                        isPlaying: currentSongId == song.id,
                        isFavorite: favoriteIds.contains(song.id),
                        subtitleSuffix: '${entry.playCount} reproducciones',
                        onTap: () {
                          ref
                              .read(playerControllerProvider.notifier)
                              .playQueue(songs, index);
                        },
                        onToggleFavorite: () {
                          ref
                              .read(favoriteIdsProvider.notifier)
                              .toggleFavorite(song.id);
                        },
                        onAddToPlaylist: () {
                          showAddToPlaylistSheet(context, ref, song);
                        },
                        onEditInfo: () {
                          showEditSongInfoDialog(context, ref, song);
                        },
                        onDeleteFromDevice: () {
                          confirmAndDeleteSong(context, ref, song);
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
