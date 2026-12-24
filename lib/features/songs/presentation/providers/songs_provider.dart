import 'package:flutter_riverpod/flutter_riverpod.dart';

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

    final profile = await ref.read(profileControllerProvider.future);
    final songs = await ref.read(getSongsUseCaseProvider)(
      hideShortAndWhatsappAudio: profile.hideShortAndWhatsappAudio,
    );
    return SongsState(permissionStatus: status, songs: songs);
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
      final songs = await ref.read(getSongsUseCaseProvider)(
        hideShortAndWhatsappAudio: profile.hideShortAndWhatsappAudio,
      );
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
