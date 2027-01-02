import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/main_shell_page.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/widgets/add_to_playlist_sheet.dart';
import '../../../online/presentation/providers/online_provider.dart';
import '../../../online/presentation/widgets/youtube_download_button.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../player/presentation/widgets/song_options_sheet.dart';
import '../providers/songs_provider.dart';
import '../widgets/delete_song_dialog.dart';
import '../widgets/edit_song_info_dialog.dart';
import '../widgets/song_tile.dart';

enum _SearchSource { local, youtube }

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  _SearchSource _source = _SearchSource.local;
  Timer? _youtubeDebounce;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(searchQueryProvider),
    );
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _youtubeDebounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _dismissKeyboard() {
    _focusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _onQueryChanged(String value) {
    ref.read(searchQueryProvider.notifier).setQuery(value);
    if (_source == _SearchSource.youtube) {
      _youtubeDebounce?.cancel();
      if (value.trim().isEmpty) {
        ref.read(youtubeSearchResultsProvider.notifier).clear();
        return;
      }
      _youtubeDebounce = Timer(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        ref.read(youtubeSearchResultsProvider.notifier).search(value);
      });
    }
  }

  void _onSubmitted(String value) {
    _dismissKeyboard();
    if (_source == _SearchSource.youtube) {
      _youtubeDebounce?.cancel();
      ref.read(youtubeSearchResultsProvider.notifier).search(value);
    }
  }

  void _switchSource(_SearchSource next) {
    if (_source == next) return;
    _dismissKeyboard();
    _youtubeDebounce?.cancel();
    setState(() => _source = next);

    if (next == _SearchSource.youtube) {
      final query = _controller.text.trim();
      final notifier = ref.read(youtubeSearchResultsProvider.notifier);
      if (query.isNotEmpty && notifier.lastQuery != query) {
        notifier.search(query);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentSongId = ref.watch(
      playerControllerProvider.select((s) => s.currentSong?.id),
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Buscar'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              onChanged: _onQueryChanged,
              onSubmitted: _onSubmitted,
              textInputAction: TextInputAction.search,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: _source == _SearchSource.local
                    ? '¿Qué quieres escuchar? (título o artista)'
                    : 'Buscar música en YouTube...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (_, value, _) {
                    if (value.text.isEmpty) return const SizedBox.shrink();
                    return IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _youtubeDebounce?.cancel();
                        _controller.clear();
                        ref.read(searchQueryProvider.notifier).clear();
                        ref
                            .read(youtubeSearchResultsProvider.notifier)
                            .clear();
                      },
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _SourceChip(
                  label: 'En tu dispositivo',
                  selected: _source == _SearchSource.local,
                  onTap: () => _switchSource(_SearchSource.local),
                ),
                const SizedBox(width: 8),
                _SourceChip(
                  label: 'YouTube',
                  icon: Icons.play_circle_outline_rounded,
                  selected: _source == _SearchSource.youtube,
                  onTap: () => _switchSource(_SearchSource.youtube),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _source == _SearchSource.local
                ? _LocalResultsList(
                    currentSongId: currentSongId,
                    onSongTapped: _dismissKeyboard,
                  )
                : _YoutubeResultsList(
                    currentSongId: currentSongId,
                    onSongTapped: _dismissKeyboard,
                    onRetry: () {
                      _dismissKeyboard();
                      ref
                          .read(youtubeSearchResultsProvider.notifier)
                          .search(_controller.text);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colorScheme.primary : AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colorScheme.onPrimary : AppColors.textPrimary,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? colorScheme.onPrimary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalResultsList extends ConsumerWidget {
  const _LocalResultsList({
    required this.currentSongId,
    required this.onSongTapped,
  });

  final int? currentSongId;
  final VoidCallback onSongTapped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(searchQueryProvider);
    final filteredSongs = ref.watch(filteredSongsProvider);
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final bottomPadding = shellBottomPadding(ref);

    if (filteredSongs.isEmpty) {
      return Center(
        child: Text(
          query.isEmpty
              ? 'No hay canciones locales disponibles.'
              : 'Sin resultados para "$query"',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemExtent: 72,
      itemCount: filteredSongs.length,
      itemBuilder: (context, index) {
        final song = filteredSongs[index];
        return SongTile(
          song: song,
          isPlaying: currentSongId == song.id,
          isFavorite: favoriteIds.contains(song.id),
          onTap: () {
            onSongTapped();
            ref
                .read(playerControllerProvider.notifier)
                .playQueue(filteredSongs, index);
          },
          onToggleFavorite: () {
            ref.read(favoriteIdsProvider.notifier).toggleFavorite(song.id);
          },
          onAddToPlaylist: () {
            onSongTapped();
            showAddToPlaylistSheet(context, ref, song);
          },
          onEditInfo: () {
            onSongTapped();
            showEditSongInfoDialog(context, ref, song);
          },
          onChangeArtwork: () {
            onSongTapped();
            pickAndSetCustomArtwork(context, song);
          },
          onDeleteFromDevice: () {
            onSongTapped();
            confirmAndDeleteSong(context, ref, song);
          },
        );
      },
    );
  }
}

class _YoutubeResultsList extends ConsumerWidget {
  const _YoutubeResultsList({
    required this.currentSongId,
    required this.onSongTapped,
    required this.onRetry,
  });

  final int? currentSongId;
  final VoidCallback onSongTapped;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trimmed = ref.watch(searchQueryProvider).trim();
    if (trimmed.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.public_rounded,
                size: 48,
                color: AppColors.textMuted,
              ),
              SizedBox(height: 12),
              Text(
                'Busca música en YouTube',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Escribe el nombre de una canción o artista para reproducirla en línea.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    final resultsAsync = ref.watch(youtubeSearchResultsProvider);
    final primary = Theme.of(context).colorScheme.primary;
    final bottomPadding = shellBottomPadding(ref);

    return resultsAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: primary),
      ),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 48,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                error.toString().replaceFirst('Exception: ', ''),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onRetry,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
      data: (songs) {
        if (songs.isEmpty) {
          return Center(
            child: Text(
              'Sin resultados en YouTube para "$trimmed"',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          );
        }

        return ListView.builder(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.only(bottom: bottomPadding),
          itemExtent: 72,
          itemCount: songs.length,
          itemBuilder: (context, index) {
            final song = songs[index];
            return SongTile(
              song: song,
              isPlaying: currentSongId == song.id,
              trailingAction: YoutubeDownloadButton(song: song),
              onTap: () async {
                onSongTapped();
                try {
                  await ref
                      .read(playerControllerProvider.notifier)
                      .playQueue(songs, index);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          e.toString().replaceFirst('Exception: ', ''),
                        ),
                      ),
                    );
                  }
                }
              },
            );
          },
        );
      },
    );
  }
}
