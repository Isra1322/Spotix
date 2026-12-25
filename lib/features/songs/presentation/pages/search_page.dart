import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/widgets/add_to_playlist_sheet.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../providers/songs_provider.dart';
import '../widgets/delete_song_dialog.dart';
import '../widgets/song_tile.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(searchQueryProvider),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final filteredSongs = ref.watch(filteredSongsProvider);
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Text(
              'Buscar',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _controller,
              onChanged: (value) {
                ref.read(searchQueryProvider.notifier).setQuery(value);
              },
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: '¿Qué quieres escuchar? (título o artista)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          ref.read(searchQueryProvider.notifier).clear();
                        },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filteredSongs.isEmpty
                ? Center(
                    child: Text(
                      query.isEmpty
                          ? 'No hay canciones locales disponibles.'
                          : 'Sin resultados para "$query"',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemExtent: 72,
                    itemCount: filteredSongs.length,
                    itemBuilder: (context, index) {
                      final song = filteredSongs[index];
                      return SongTile(
                        song: song,
                        isPlaying: currentSongId == song.id,
                        isFavorite: favoriteIds.contains(song.id),
                        onTap: () {
                          ref
                              .read(playerControllerProvider.notifier)
                              .playQueue(filteredSongs, index);
                        },
                        onToggleFavorite: () {
                          ref
                              .read(favoriteIdsProvider.notifier)
                              .toggleFavorite(song.id);
                        },
                        onAddToPlaylist: () {
                          showAddToPlaylistSheet(context, ref, song);
                        },
                        onDeleteFromDevice: () {
                          confirmAndDeleteSong(context, ref, song);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
