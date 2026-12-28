import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/library_provider.dart';
import '../widgets/add_to_playlist_sheet.dart';
import 'favorites_page.dart';
import 'most_played_page.dart';
import 'playlist_detail_page.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);
    final favoriteCount = ref.watch(favoriteSongsProvider).length;
    final mostPlayedCount = ref.watch(mostPlayedSongsProvider).length;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          backgroundColor: AppColors.background,
          title: const Text('Tu Biblioteca'),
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

        // Pinned smart collections: Favorites & Most Played
        SliverToBoxAdapter(
          child: Column(
            children: [
              _LibraryPinnedTile(
                title: 'Tus me gusta',
                subtitle: 'Playlist • $favoriteCount canciones',
                icon: Icons.favorite_rounded,
                gradientColors: const [Color(0xFF450AF5), Color(0xFFC4EFD9)],
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FavoritesPage(),
                    ),
                  );
                },
              ),
              _LibraryPinnedTile(
                title: 'Más escuchadas',
                subtitle: 'Ranking automático • $mostPlayedCount canciones',
                icon: Icons.trending_up_rounded,
                gradientColors: const [Color(0xFF1DB954), Color(0xFF145A32)],
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MostPlayedPage(),
                    ),
                  );
                },
              ),
              const Divider(
                color: AppColors.surfaceElevated,
                height: 20,
                indent: 16,
                endIndent: 16,
              ),
            ],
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
                  leading: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.folder_copy_rounded,
                      color: AppColors.textSecondary,
                      size: 28,
                    ),
                  ),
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

        const SliverToBoxAdapter(child: SizedBox(height: 96)),
      ],
    );
  }
}

class _LibraryPinnedTile extends StatelessWidget {
  const _LibraryPinnedTile({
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
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: onTap,
      leading: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
        ),
        child: Icon(icon, color: Colors.white, size: 28),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
      ),
    );
  }
}
