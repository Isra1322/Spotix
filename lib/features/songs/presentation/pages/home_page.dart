import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../equalizer/presentation/pages/equalizer_page.dart';
import '../../../library/presentation/pages/favorites_page.dart';
import '../../../library/presentation/pages/most_played_page.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/widgets/add_to_playlist_sheet.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../profile/presentation/pages/profile_settings_page.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../providers/songs_provider.dart';
import '../widgets/delete_song_dialog.dart';
import '../widgets/edit_song_info_dialog.dart';
import '../widgets/song_tile.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  String _greeting(String? userName) {
    final hour = DateTime.now().hour;
    final base = hour < 12
        ? 'Buenos días'
        : (hour < 19 ? 'Buenas tardes' : 'Buenas noches');
    final trimmed = userName?.trim() ?? '';
    return trimmed.isEmpty ? base : '$base, $trimmed';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songsAsync = ref.watch(songsControllerProvider);
    final songs = songsAsync.value?.songs ?? const [];
    final favoriteSongs = ref.watch(favoriteSongsProvider);
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final mostPlayed = ref.watch(mostPlayedSongsProvider);
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );
    final profile = ref.watch(profileControllerProvider).value;
    final avatarPath = profile?.avatarPath;
    final hasAvatar =
        avatarPath != null && File(avatarPath).existsSync();

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () => ref.read(songsControllerProvider.notifier).refreshSongs(),
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            backgroundColor: AppColors.background,
            title: Text(
              _greeting(profile?.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Actualizar canciones',
                onPressed: () {
                  ref.read(songsControllerProvider.notifier).refreshSongs();
                },
              ),
              IconButton(
                icon: const Icon(Icons.graphic_eq_rounded),
                tooltip: 'Ecualizador',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EqualizerPage(),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12, left: 4),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ProfileSettingsPage(),
                      ),
                    );
                  },
                  child: Tooltip(
                    message: 'Perfil',
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.surfaceElevated,
                      backgroundImage:
                          hasAvatar ? FileImage(File(avatarPath)) : null,
                      child: !hasAvatar
                          ? const Icon(
                              Icons.person_rounded,
                              size: 20,
                              color: AppColors.textPrimary,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Quick access cards (Favoritos & Más Escuchadas)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 3.0,
              ),
              delegate: SliverChildListDelegate([
                _QuickAccessCard(
                  title: 'Tus me gusta',
                  subtitle: '${favoriteSongs.length} canciones',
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
                _QuickAccessCard(
                  title: 'Más escuchadas',
                  subtitle: '${mostPlayed.length} en ranking',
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
                              isCircular: true,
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
                                    ? AppColors.primary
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

          // Recent songs section
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'Canciones recientes',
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
                  onDeleteFromDevice: () {
                    confirmAndDeleteSong(context, ref, song);
                  },
                );
              },
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 96)),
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
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 54,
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
