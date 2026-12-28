import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../songs/presentation/widgets/delete_song_dialog.dart';
import '../../../songs/presentation/widgets/edit_song_info_dialog.dart';
import '../../../songs/presentation/widgets/song_tile.dart';
import '../providers/library_provider.dart';
import '../widgets/add_to_playlist_sheet.dart';

class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoriteSongs = ref.watch(favoriteSongsProvider);
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Tus me gusta'),
        actions: [
          if (favoriteSongs.isNotEmpty)
            IconButton(
              icon: const Icon(
                Icons.play_circle_fill_rounded,
                color: AppColors.primary,
                size: 32,
              ),
              onPressed: () {
                ref
                    .read(playerControllerProvider.notifier)
                    .playQueue(favoriteSongs, 0);
              },
              tooltip: 'Reproducir todo',
            ),
        ],
      ),
      body: favoriteSongs.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.favorite_border_rounded,
                      size: 56,
                      color: AppColors.textMuted,
                    ),
                    SizedBox(height: 14),
                    Text(
                      'Aún no tienes canciones favoritas',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Toca el corazón en cualquier canción para guardarla aquí.',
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
              itemCount: favoriteSongs.length,
              itemBuilder: (context, index) {
                final song = favoriteSongs[index];
                return SongTile(
                  song: song,
                  isPlaying: currentSongId == song.id,
                  isFavorite: true,
                  onTap: () {
                    ref
                        .read(playerControllerProvider.notifier)
                        .playQueue(favoriteSongs, index);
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
                );
              },
            ),
    );
  }
}
