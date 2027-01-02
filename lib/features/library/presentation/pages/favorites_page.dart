import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/main_shell_page.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/song_options_sheet.dart';
import '../../../songs/presentation/widgets/delete_song_dialog.dart';
import '../../../songs/presentation/widgets/edit_song_info_dialog.dart';
import '../../../songs/presentation/widgets/song_tile.dart';
import '../providers/library_provider.dart';
import '../widgets/add_to_playlist_sheet.dart';

class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final favoriteSongs = ref.watch(favoriteSongsProvider);
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );
    final bottomPadding = shellBottomPadding(ref);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Favoritas'),
        actions: [
          if (favoriteSongs.isNotEmpty)
            IconButton(
              icon: Icon(
                Icons.play_circle_fill_rounded,
                color: primary,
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
                      Icons.star_border_rounded,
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
                      'Marca tus canciones preferidas para guardarlas aquí.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.only(bottom: bottomPadding),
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
                  onChangeArtwork: () {
                    pickAndSetCustomArtwork(context, song);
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
