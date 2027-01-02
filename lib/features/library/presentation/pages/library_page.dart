import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/main_shell_page.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../providers/library_provider.dart';
import '../widgets/add_to_playlist_sheet.dart';
import 'favorites_page.dart';
import 'most_played_page.dart';
import 'playlist_detail_page.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final playlistsAsync = ref.watch(playlistsProvider);
    final favoriteCount = ref.watch(favoriteSongsProvider).length;
    final mostPlayedCount = ref.watch(mostPlayedSongsProvider).length;
    final bottomPadding = shellBottomPadding(ref);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          backgroundColor: AppColors.background,
          title: const Text('Colección'),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_rounded, size: 28),
              tooltip: 'Crear playlist',
              onPressed: () async {
                final name = await showPlaylistNameDialog(
                  context,
                  title: 'Nueva playlist',
                  confirmLabel: 'Crear',
                );
                if (name == null || name.isEmpty) return;
                await ref.read(playlistsProvider.notifier).createPlaylist(name);
              },
            ),
          ],
        ),

        // 2x1 Grid for Favorites & Most Played
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.3,
            ),
            delegate: SliverChildListDelegate([
              _CollectionCard(
                title: 'Favoritas',
                subtitle: '$favoriteCount canciones',
                icon: Icons.star_rounded,
                gradientColors: [colorScheme.primary, colorScheme.secondary],
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FavoritesPage(),
                    ),
                  );
                },
              ),
              _CollectionCard(
                title: 'Más escuchadas',
                subtitle: '$mostPlayedCount en ranking',
                icon: Icons.trending_up_rounded,
                gradientColors: [colorScheme.secondary, colorScheme.primary],
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MostPlayedPage(),
                    ),
                  );
                },
              ),
            ]),
          ),
        ),

        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Playlists',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),

        // User playlists
        playlistsAsync.when(
          data: (playlists) {
            if (playlists.isEmpty) {
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.queue_music_rounded,
                        size: 52,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Aún no tienes playlists personales',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Crea carpetas o playlists para organizar tu música local.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final name = await showPlaylistNameDialog(
                            context,
                            title: 'Nueva playlist',
                            confirmLabel: 'Crear',
                          );
                          if (name == null || name.isEmpty) return;
                          await ref
                              .read(playlistsProvider.notifier)
                              .createPlaylist(name);
                        },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Crear playlist'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return SliverList.builder(
              itemCount: playlists.length,
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: PlaylistArtworkCollage(playlistId: playlist.id),
                  title: Text(
                    playlist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Playlist • ${playlist.songCount} canciones',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PlaylistDetailPage(playlistId: playlist.id),
                      ),
                    );
                  },
                  trailing: PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      color: AppColors.textSecondary,
                    ),
                    color: AppColors.surfaceElevated,
                    onSelected: (value) async {
                      if (value == 'rename') {
                        final newName = await showPlaylistNameDialog(
                          context,
                          title: 'Renombrar playlist',
                          confirmLabel: 'Guardar',
                          initialValue: playlist.name,
                        );
                        if (newName == null || newName.isEmpty) return;
                        await ref
                            .read(playlistsProvider.notifier)
                            .renamePlaylist(playlist.id, newName);
                      } else if (value == 'delete') {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            scrollable: true,
                            title: const Text('Eliminar playlist'),
                            content: Text(
                              '¿Seguro que quieres eliminar "${playlist.name}"?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(false),
                                child: const Text(
                                  'Cancelar',
                                  style:
                                      TextStyle(color: AppColors.textSecondary),
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.error,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(true),
                                child: const Text('Eliminar'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await ref
                              .read(playlistsProvider.notifier)
                              .deletePlaylist(playlist.id);
                        }
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Row(
                          children: [
                            Icon(Icons.edit_rounded, size: 20),
                            SizedBox(width: 12),
                            Text('Renombrar'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: AppColors.error,
                            ),
                            SizedBox(width: 12),
                            Text(
                              'Eliminar',
                              style: TextStyle(color: AppColors.error),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (e, _) => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error al cargar playlists: $e'),
            ),
          ),
        ),

        SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
      ],
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradientColors,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradientColors,
                  ),
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlaylistArtworkCollage extends ConsumerWidget {
  const PlaylistArtworkCollage({
    super.key,
    required this.playlistId,
    this.size = 52,
  });

  final int playlistId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(playlistSongsProvider(playlistId));

    if (songs.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(
          Icons.queue_music_rounded,
          color: AppColors.textSecondary,
          size: 26,
        ),
      );
    }

    if (songs.length < 4) {
      final first = songs.first;
      return SongArtwork(
        songId: first.id,
        imageUrl: first.thumbnailUrl,
        size: size,
        borderRadius: 8,
      );
    }

    final half = size / 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                SongArtwork(
                  songId: songs[0].id,
                  imageUrl: songs[0].thumbnailUrl,
                  size: half,
                  borderRadius: 0,
                ),
                SongArtwork(
                  songId: songs[1].id,
                  imageUrl: songs[1].thumbnailUrl,
                  size: half,
                  borderRadius: 0,
                ),
              ],
            ),
            Row(
              children: [
                SongArtwork(
                  songId: songs[2].id,
                  imageUrl: songs[2].thumbnailUrl,
                  size: half,
                  borderRadius: 0,
                ),
                SongArtwork(
                  songId: songs[3].id,
                  imageUrl: songs[3].thumbnailUrl,
                  size: half,
                  borderRadius: 0,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
