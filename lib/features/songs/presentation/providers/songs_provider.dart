import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../library/presentation/providers/library_provider.dart';
import '../../../player/presentation/providers/player_provider.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../data/datasources/songs_local_datasource.dart';
import '../../data/repositories/songs_repository_impl.dart';
import '../../domain/entities/song_entity.dart';
import '../../domain/repositories/songs_repository.dart';
import '../../domain/usecases/get_songs_usecase.dart';
import '../../domain/usecases/search_songs_usecase.dart';

final songsLocalDataSourceProvider = Provider<SongsLocalDataSource>((ref) {
  return SongsLocalDataSourceImpl();
});

final songsRepositoryProvider = Provider<SongsRepository>((ref) {
  return SongsRepositoryImpl(ref.watch(songsLocalDataSourceProvider));
});

final getSongsUseCaseProvider = Provider<GetSongsUseCase>((ref) {
  return GetSongsUseCase(ref.watch(songsRepositoryProvider));
});

final searchSongsUseCaseProvider = Provider<SearchSongsUseCase>((ref) {
  return const SearchSongsUseCase();
});

class SongsState {
  const SongsState({
    required this.permissionStatus,
    required this.songs,
  });

  final AudioPermissionStatus permissionStatus;
  final List<SongEntity> songs;

  bool get hasPermission => permissionStatus == AudioPermissionStatus.granted;
}

class SongsController extends AsyncNotifier<SongsState> {
  @override
  Future<SongsState> build() async {
    return _loadWithPermissionRequest();
  }

  Future<SongsState> _loadWithPermissionRequest() async {
    final repository = ref.read(songsRepositoryProvider);
    var status = await repository.checkPermissionStatus();
    if (status != AudioPermissionStatus.granted) {
      status = await repository.requestPermission();
    }

    if (status != AudioPermissionStatus.granted) {
      return SongsState(permissionStatus: status, songs: const []);
    }

    if (Platform.isAndroid) {
      final notifStatus = await Permission.notification.status;
      if (!notifStatus.isGranted && !notifStatus.isPermanentlyDenied) {
        await Permission.notification.request();
      }
    }

    final profile = await ref.read(profileControllerProvider.future);
    final rawSongs = await ref.read(getSongsUseCaseProvider)(
      hideShortAndWhatsappAudio: profile.hideShortAndWhatsappAudio,
    );
    final songs = await _applyMetadataOverrides(rawSongs);
    return SongsState(permissionStatus: status, songs: songs);
  }

  Future<List<SongEntity>> _applyMetadataOverrides(
    List<SongEntity> songs,
  ) async {
    final overrides = await ref.read(customSongMetadataProvider.future);
    if (overrides.isEmpty) return songs;
    return songs.map((song) {
      final override = overrides[song.id];
      if (override == null) return song;
      return song.copyWith(title: override.title, artist: override.artist);
    }).toList();
  }

  Future<void> retryPermission() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_loadWithPermissionRequest);
  }

  Future<void> refreshSongs() async {
    final current = state.value;
    if (current == null || !current.hasPermission) {
      await retryPermission();
      return;
    }

    state = await AsyncValue.guard(() async {
      final profile = await ref.read(profileControllerProvider.future);
      final rawSongs = await ref.read(getSongsUseCaseProvider)(
        hideShortAndWhatsappAudio: profile.hideShortAndWhatsappAudio,
      );
      final songs = await _applyMetadataOverrides(rawSongs);
      return SongsState(
        permissionStatus: AudioPermissionStatus.granted,
        songs: songs,
      );
    });
  }

  Future<bool> deleteSongFromDevice(SongEntity song) async {
    final deleted = await ref.read(songsRepositoryProvider).deleteSong(song);
    if (!deleted) return false;

    await ref.read(libraryRepositoryProvider).removeSongReferences(song.id);
    ref.invalidate(favoriteIdsProvider);
    ref.invalidate(playlistsProvider);
    ref.invalidate(playlistSongIdsProvider);
    ref.invalidate(playStatsProvider);

    await ref.read(playerControllerProvider.notifier).handleSongDeleted(song.id);
    await refreshSongs();
    return true;
  }
}

final songsControllerProvider =
    AsyncNotifierProvider<SongsController, SongsState>(SongsController.new);

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;
  void clear() => state = '';
}

final searchQueryProvider =
    NotifierProvider<SearchQueryNotifier, String>(SearchQueryNotifier.new);

final filteredSongsProvider = Provider<List<SongEntity>>((ref) {
  final songsAsync = ref.watch(songsControllerProvider);
  final query = ref.watch(searchQueryProvider);
  final searchUseCase = ref.watch(searchSongsUseCaseProvider);

  final songs = songsAsync.value?.songs ?? const <SongEntity>[];
  return searchUseCase(songs, query);
});

enum SongSortOrder {
  newest,
  oldest,
  alphabetical,
}

class SongSortOrderNotifier extends Notifier<SongSortOrder> {
  static const String _prefsKey = 'blue_up_song_sort_order';

  @override
  SongSortOrder build() {
    _loadSavedOrder();
    return SongSortOrder.newest;
  }

  Future<void> _loadSavedOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString(_prefsKey);
      if (savedName == null || savedName.isEmpty) return;
      final match = SongSortOrder.values
          .where((order) => order.name == savedName)
          .firstOrNull;
      if (match != null && match != state) {
        state = match;
      }
    } catch (_) {
      // Ignore SharedPreferences read errors and keep default order.
    }
  }

  Future<void> setSortOrder(SongSortOrder order) async {
    state = order;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, order.name);
    } catch (_) {
      // Ignore SharedPreferences write errors.
    }
  }
}

final songSortOrderProvider =
    NotifierProvider<SongSortOrderNotifier, SongSortOrder>(
  SongSortOrderNotifier.new,
);

final sortedSongsProvider = Provider<List<SongEntity>>((ref) {
  final songsAsync = ref.watch(songsControllerProvider);
  final sortOrder = ref.watch(songSortOrderProvider);
  final songs = List<SongEntity>.from(
    songsAsync.value?.songs ?? const <SongEntity>[],
  );

  switch (sortOrder) {
    case SongSortOrder.newest:
      songs.sort((a, b) {
        final cmp = (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    case SongSortOrder.oldest:
      songs.sort((a, b) {
        final cmp = (a.dateAdded ?? 0).compareTo(b.dateAdded ?? 0);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    case SongSortOrder.alphabetical:
      songs.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
  }

  return songs;
});
