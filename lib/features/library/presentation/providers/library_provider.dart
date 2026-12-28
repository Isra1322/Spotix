import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/song_artwork.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../../songs/presentation/providers/songs_provider.dart';
import '../../data/datasources/library_local_datasource.dart';
import '../../data/repositories/library_repository_impl.dart';
import '../../domain/entities/play_stat_entity.dart';
import '../../domain/entities/playlist_entity.dart';
import '../../domain/entities/song_metadata_override.dart';
import '../../domain/repositories/library_repository.dart';

final libraryLocalDataSourceProvider = Provider<LibraryLocalDataSource>((ref) {
  return LibraryLocalDataSourceImpl();
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepositoryImpl(ref.watch(libraryLocalDataSourceProvider));
});

class FavoriteIdsNotifier extends AsyncNotifier<Set<int>> {
  @override
  Future<Set<int>> build() {
    return ref.read(libraryRepositoryProvider).getFavoriteSongIds();
  }

  Future<bool> toggleFavorite(int songId) async {
    final isNowFavorite =
        await ref.read(libraryRepositoryProvider).toggleFavorite(songId);
    final current = state.value ?? <int>{};
    final updated = Set<int>.from(current);
    if (isNowFavorite) {
      updated.add(songId);
    } else {
      updated.remove(songId);
    }
    state = AsyncData(updated);
    return isNowFavorite;
  }
}

final favoriteIdsProvider =
    AsyncNotifierProvider<FavoriteIdsNotifier, Set<int>>(
  FavoriteIdsNotifier.new,
);

class PlaylistsNotifier extends AsyncNotifier<List<PlaylistEntity>> {
  @override
  Future<List<PlaylistEntity>> build() {
    return ref.read(libraryRepositoryProvider).getPlaylists();
  }

  Future<PlaylistEntity> createPlaylist(String name) async {
    final created =
        await ref.read(libraryRepositoryProvider).createPlaylist(name);
    ref.invalidateSelf();
    await future;
    return created;
  }

  Future<void> renamePlaylist(int playlistId, String newName) async {
    await ref
        .read(libraryRepositoryProvider)
        .renamePlaylist(playlistId, newName);
    ref.invalidateSelf();
  }

  Future<void> deletePlaylist(int playlistId) async {
    await ref.read(libraryRepositoryProvider).deletePlaylist(playlistId);
    ref.invalidateSelf();
    ref.invalidate(playlistSongIdsProvider(playlistId));
  }

  Future<void> addSongToPlaylist(int playlistId, int songId) async {
    await ref
        .read(libraryRepositoryProvider)
        .addSongToPlaylist(playlistId, songId);
    ref.invalidateSelf();
    ref.invalidate(playlistSongIdsProvider(playlistId));
  }

  Future<void> removeSongFromPlaylist(int playlistId, int songId) async {
    await ref
        .read(libraryRepositoryProvider)
        .removeSongFromPlaylist(playlistId, songId);
    ref.invalidateSelf();
    ref.invalidate(playlistSongIdsProvider(playlistId));
  }
}

final playlistsProvider =
    AsyncNotifierProvider<PlaylistsNotifier, List<PlaylistEntity>>(
  PlaylistsNotifier.new,
);

final playlistSongIdsProvider =
    FutureProvider.family<List<int>, int>((ref, playlistId) {
  return ref.read(libraryRepositoryProvider).getPlaylistSongIds(playlistId);
});

final playlistSongsProvider =
    Provider.family<List<SongEntity>, int>((ref, playlistId) {
  final allSongs = ref.watch(songsControllerProvider).value?.songs ?? const [];
  final songIds = ref.watch(playlistSongIdsProvider(playlistId)).value ?? const [];

  final songMap = {for (final song in allSongs) song.id: song};
  return [
    for (final id in songIds)
      if (songMap.containsKey(id)) songMap[id]!,
  ];
});

class PlayStatsNotifier extends AsyncNotifier<List<PlayStatEntity>> {
  @override
  Future<List<PlayStatEntity>> build() {
    return ref.read(libraryRepositoryProvider).getTopPlayedStats();
  }

  Future<void> recordPlay(int songId) async {
    await ref.read(libraryRepositoryProvider).recordPlay(songId);
    ref.invalidateSelf();
  }
}

final playStatsProvider =
    AsyncNotifierProvider<PlayStatsNotifier, List<PlayStatEntity>>(
  PlayStatsNotifier.new,
);

final favoriteSongsProvider = Provider<List<SongEntity>>((ref) {
  final allSongs = ref.watch(songsControllerProvider).value?.songs ?? const [];
  final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};

  return allSongs.where((song) => favoriteIds.contains(song.id)).toList();
});

typedef RankedSong = ({SongEntity song, int playCount});

final mostPlayedSongsProvider = Provider<List<RankedSong>>((ref) {
  final allSongs = ref.watch(songsControllerProvider).value?.songs ?? const [];
  final stats = ref.watch(playStatsProvider).value ?? const <PlayStatEntity>[];

  final songMap = {for (final song in allSongs) song.id: song};
  return [
    for (final stat in stats)
      if (songMap.containsKey(stat.songId))
        (song: songMap[stat.songId]!, playCount: stat.playCount),
  ];
});

class CustomArtworksNotifier extends AsyncNotifier<Map<int, String>> {
  @override
  Future<Map<int, String>> build() {
    return ref.read(libraryRepositoryProvider).getCustomArtworks();
  }

  Future<String?> setCustomArtwork(int songId, String sourceImagePath) async {
    final savedPath = await ref
        .read(libraryRepositoryProvider)
        .setCustomArtwork(songId, sourceImagePath);
    if (savedPath == null) return null;

    SongArtwork.invalidateCache(songId);
    final current = state.value ?? const <int, String>{};
    state = AsyncData({...current, songId: savedPath});

    final song = ref
        .read(songsControllerProvider)
        .value
        ?.songs
        .where((s) => s.id == songId)
        .firstOrNull;
    final dataPath = song?.dataPath ?? '';

    debugPrint(
      'Spotix setCustomArtwork: songId=$songId dataPath=$dataPath coverPath=$savedPath',
    );
    final embedded = await ref.read(libraryRepositoryProvider).writeAudioTags(
          songId: songId,
          dataPath: dataPath,
          coverPath: savedPath,
        );
    debugPrint('Spotix setCustomArtwork writeAudioTags result=$embedded');

    return savedPath;
  }

  Future<void> removeCustomArtwork(int songId) async {
    await ref.read(libraryRepositoryProvider).removeCustomArtwork(songId);
    SongArtwork.invalidateCache(songId);
    final current = Map<int, String>.from(state.value ?? const <int, String>{});
    current.remove(songId);
    state = AsyncData(current);
  }
}

final customArtworksProvider =
    AsyncNotifierProvider<CustomArtworksNotifier, Map<int, String>>(
  CustomArtworksNotifier.new,
);

class CustomSongMetadataNotifier
    extends AsyncNotifier<Map<int, SongMetadataOverride>> {
  @override
  Future<Map<int, SongMetadataOverride>> build() {
    return ref.read(libraryRepositoryProvider).getCustomSongMetadata();
  }

  Future<void> setMetadata(int songId, String title, String artist) async {
    final trimmedTitle = title.trim();
    final trimmedArtist = artist.trim();
    if (trimmedTitle.isEmpty || trimmedArtist.isEmpty) return;

    await ref
        .read(libraryRepositoryProvider)
        .setCustomSongMetadata(songId, trimmedTitle, trimmedArtist);

    final dataPath = ref
            .read(songsControllerProvider)
            .value
            ?.songs
            .where((s) => s.id == songId)
            .firstOrNull
            ?.dataPath ??
        '';
    await ref.read(libraryRepositoryProvider).writeAudioTags(
          songId: songId,
          dataPath: dataPath,
          title: trimmedTitle,
          artist: trimmedArtist,
        );

    final current = state.value ?? const <int, SongMetadataOverride>{};
    state = AsyncData({
      ...current,
      songId: SongMetadataOverride(
        title: trimmedTitle,
        artist: trimmedArtist,
      ),
    });

    await ref.read(songsControllerProvider.notifier).refreshSongs();
  }
}

final customSongMetadataProvider = AsyncNotifierProvider<
    CustomSongMetadataNotifier, Map<int, SongMetadataOverride>>(
  CustomSongMetadataNotifier.new,
);
