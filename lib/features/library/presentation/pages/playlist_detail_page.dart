import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/main_shell_page.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/song_options_sheet.dart';
import '../../../songs/presentation/providers/songs_provider.dart';
import '../../../songs/presentation/widgets/delete_song_dialog.dart';
import '../../../songs/presentation/widgets/edit_song_info_dialog.dart';
import '../../../songs/presentation/widgets/song_tile.dart';
import '../providers/library_provider.dart';

class PlaylistDetailPage extends ConsumerWidget {
  const PlaylistDetailPage({super.key, required this.playlistId});

  final int playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    final playlist = playlists.where((p) => p.id == playlistId).firstOrNull;
    final songs = ref.watch(playlistSongsProvider(playlistId));
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );
    final bottomPadding = shellBottomPadding(ref);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(playlist?.name ?? 'Playlist'),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_add_rounded),
            tooltip: 'Agregar canciones',
            onPressed: () => _showPickSongsSheet(context, ref),
          ),
          if (songs.isNotEmpty)
            IconButton(
              icon: Icon(
                Icons.play_circle_fill_rounded,
                color: primary,
                size: 32,
              ),
              tooltip: 'Reproducir todo',
              onPressed: () {
                ref
                    .read(playerControllerProvider.notifier)
                    .playQueue(songs, 0, sourcePlaylistId: playlistId);
              },
            ),
        ],
      ),
      body: songs.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.music_note_rounded,
                      size: 56,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Playlist vacía',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Agrega canciones de tu dispositivo para escucharlas aquí.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () => _showPickSongsSheet(context, ref),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Agregar canciones'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.only(bottom: bottomPadding),
              itemExtent: 72,
              itemCount: songs.length,
              itemBuilder: (context, index) {
                final song = songs[index];
                return SongTile(
                  song: song,
                  isPlaying: currentSongId == song.id,
                  isFavorite: favoriteIds.contains(song.id),
                  onTap: () {
                    ref
                        .read(playerControllerProvider.notifier)
                        .playQueue(songs, index, sourcePlaylistId: playlistId);
                  },
                  onToggleFavorite: () {
                    ref
                        .read(favoriteIdsProvider.notifier)
                        .toggleFavorite(song.id);
                  },
                  onRemoveFromPlaylist: () async {
                    await ref
                        .read(playlistsProvider.notifier)
                        .removeSongFromPlaylist(playlistId, song.id);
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

  Future<void> _showPickSongsSheet(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (sheetContext, scrollController) {
          return _PickSongsSheet(
            playlistId: playlistId,
            scrollController: scrollController,
          );
        },
      ),
    );
  }
}

class _PickSongsSheet extends ConsumerWidget {
  const _PickSongsSheet({
    required this.playlistId,
    required this.scrollController,
  });

  final int playlistId;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final allSongs = ref.watch(songsControllerProvider).value?.songs ?? const [];
    final existingIds =
        (ref.watch(playlistSongIdsProvider(playlistId)).value ?? const [])
            .toSet();

    return Column(
      children: [
        const SizedBox(height: 12),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.textMuted,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Agregar canciones a la playlist',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const Divider(color: AppColors.surfaceHighlight, height: 1),
        Expanded(
          child: allSongs.isEmpty
              ? const Center(
                  child: Text(
                    'No hay canciones locales disponibles.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  controller: scrollController,
                  itemCount: allSongs.length,
                  itemBuilder: (context, index) {
                    final song = allSongs[index];
                    final isAdded = existingIds.contains(song.id);
                    return ListTile(
                      leading: SongArtwork(songId: song.id, size: 44),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          isAdded
                              ? Icons.check_circle_rounded
                              : Icons.add_circle_outline_rounded,
                          color: isAdded
                              ? primary
                              : AppColors.textSecondary,
                        ),
                        onPressed: () async {
                          final notifier = ref.read(playlistsProvider.notifier);
                          if (isAdded) {
                            await notifier.removeSongFromPlaylist(
                              playlistId,
                              song.id,
                            );
                          } else {
                            await notifier.addSongToPlaylist(
                              playlistId,
                              song.id,
                            );
                          }
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
