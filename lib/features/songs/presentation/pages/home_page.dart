import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/main_shell_page.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../equalizer/presentation/pages/equalizer_page.dart';
import '../../../equalizer/presentation/providers/equalizer_provider.dart';
import '../../../library/presentation/pages/favorites_page.dart';
import '../../../library/presentation/pages/most_played_page.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/widgets/add_to_playlist_sheet.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/song_options_sheet.dart';
import '../../../profile/presentation/pages/profile_settings_page.dart';
import '../providers/songs_provider.dart';
import '../widgets/delete_song_dialog.dart';
import '../widgets/edit_song_info_dialog.dart';
import '../widgets/song_tile.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final songs = ref.watch(sortedSongsProvider);
    final sortOrder = ref.watch(songSortOrderProvider);
    final favoriteSongs = ref.watch(favoriteSongsProvider);
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final mostPlayed = ref.watch(mostPlayedSongsProvider);
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );
    final isEqEnabled = ref.watch(
      equalizerControllerProvider.select((s) => s.isEnabled),
    );
    final bottomPadding = shellBottomPadding(ref);

    return RefreshIndicator(
      color: colorScheme.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () => ref.read(songsControllerProvider.notifier).refreshSongs(),
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            backgroundColor: AppColors.background,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Blue Up',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colorScheme.primary,
                        colorScheme.secondary,
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.search_rounded),
                tooltip: 'Buscar',
                onPressed: () {
                  ref.read(mainTabIndexProvider.notifier).setIndex(1);
                },
              ),
              IconButton(
                icon: Icon(
                  Icons.graphic_eq_rounded,
                  color: isEqEnabled ? colorScheme.primary : null,
                ),
                tooltip: 'Ecualizador',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EqualizerPage(),
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.settings_rounded),
                tooltip: 'Ajustes',
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileSettingsPage(),
                    ),
                  );
                },
              ),
            ],
          ),

          // Quick access cards (Favoritas & Más escuchadas)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.8,
              ),
              delegate: SliverChildListDelegate([
                _QuickAccessCard(
                  title: 'Favoritas',
                  subtitle: '${favoriteSongs.length} canciones',
                  icon: Icons.star_rounded,
                  gradientColors: [
                    colorScheme.primary,
                    colorScheme.secondary,
                  ],
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const FavoritesPage(),
                      ),
                    );
                  },
                ),
                _QuickAccessCard(
                  title: 'Más escuchadas',
                  subtitle: '${mostPlayed.length} en ranking',
                  icon: Icons.trending_up_rounded,
                  gradientColors: [
                    colorScheme.secondary,
                    colorScheme.primary,
                  ],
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

          // Most played horizontal preview
          if (mostPlayed.isNotEmpty) ...[
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Text(
                  'Tus más escuchadas',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 176,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: mostPlayed.take(10).length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = mostPlayed[index];
                    final topSongs = mostPlayed.map((e) => e.song).toList();
                    return GestureDetector(
                      onTap: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .playQueue(topSongs, index);
                      },
                      child: SizedBox(
                        width: 124,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SongArtwork(
                              songId: item.song.id,
                              size: 124,
                              borderRadius: 12,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: currentSongId == item.song.id
                                    ? colorScheme.primary
                                    : AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${item.playCount} reprod.',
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
                    );
                  },
                ),
              ),
            ),
          ],

          // Tu música section
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tu música',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (songs.isNotEmpty)
                    Text(
                      '${songs.length} en total',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  PopupMenuButton<SongSortOrder>(
                    icon: const Icon(
                      Icons.sort_rounded,
                      color: AppColors.textSecondary,
                    ),
                    tooltip: 'Ordenar canciones',
                    color: AppColors.surfaceElevated,
                    onSelected: (order) {
                      ref
                          .read(songSortOrderProvider.notifier)
                          .setSortOrder(order);
                    },
                    itemBuilder: (_) => [
                      _buildSortMenuItem(
                        order: SongSortOrder.newest,
                        label: 'Más recientes',
                        current: sortOrder,
                        primary: colorScheme.primary,
                      ),
                      _buildSortMenuItem(
                        order: SongSortOrder.oldest,
                        label: 'Más antiguas',
                        current: sortOrder,
                        primary: colorScheme.primary,
                      ),
                      _buildSortMenuItem(
                        order: SongSortOrder.alphabetical,
                        label: 'Alfabético (A-Z)',
                        current: sortOrder,
                        primary: colorScheme.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (songs.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No se encontraron archivos de audio en tu dispositivo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ),
            )
          else
            SliverFixedExtentList.builder(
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
                  onChangeArtwork: () {
                    pickAndSetCustomArtwork(context, song);
                  },
                  onDeleteFromDevice: () {
                    confirmAndDeleteSong(context, ref, song);
                  },
                );
              },
            ),

          SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
        ],
      ),
    );
  }

  PopupMenuItem<SongSortOrder> _buildSortMenuItem({
    required SongSortOrder order,
    required String label,
    required SongSortOrder current,
    required Color primary,
  }) {
    final isSelected = order == current;
    return PopupMenuItem<SongSortOrder>(
      value: order,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? primary : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          if (isSelected) Icon(Icons.check_rounded, size: 18, color: primary),
        ],
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  const _QuickAccessCard({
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
        child: Row(
          children: [
            Container(
              width: 52,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradientColors,
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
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
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
