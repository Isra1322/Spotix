import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../library/domain/entities/song_metadata_override.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../online/presentation/providers/online_provider.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../data/datasources/spotix_audio_handler.dart';
import '../../data/repositories/player_repository_impl.dart';
import '../../domain/entities/player_state_entity.dart';
import '../../domain/repositories/player_repository.dart';

final audioHandlerProvider = Provider<SpotixAudioHandler>((ref) {
  final handler = SpotixAudioHandler();
  ref.onDispose(handler.disposeHandler);
  return handler;
});

final playerRepositoryProvider = Provider<PlayerRepository>((ref) {
  final handler = ref.watch(audioHandlerProvider);
  handler.onSongPlayCounted = (songId) async {
    await ref.read(playStatsProvider.notifier).recordPlay(songId);
  };
  handler.onToggleFavoriteRequested = (songId) {
    return ref.read(favoriteIdsProvider.notifier).toggleFavorite(songId);
  };
  handler.onResolveYoutubeStreamUrls = (videoId) {
    return ref.read(onlineRepositoryProvider).getAudioStreamUrls(videoId);
  };

  final initialFavorites = ref.read(favoriteIdsProvider).value;
  if (initialFavorites != null) {
    handler.updateFavoriteIds(initialFavorites);
  }
  ref.listen<AsyncValue<Set<int>>>(favoriteIdsProvider, (_, next) {
    final ids = next.value;
    if (ids != null) {
      handler.updateFavoriteIds(ids);
    }
  });

  final initialArtworks = ref.read(customArtworksProvider).value;
  if (initialArtworks != null) {
    handler.updateCustomArtworks(initialArtworks);
  }
  ref.listen<AsyncValue<Map<int, String>>>(customArtworksProvider, (prev, next) {
    final nextMap = next.value;
    if (nextMap == null) return;
    handler.updateCustomArtworks(nextMap);

    final currentSongId = handler.currentPlayerState.currentSong?.id;
    if (currentSongId != null) {
      final prevPath = prev?.value?[currentSongId];
      final nextPath = nextMap[currentSongId];
      if (prevPath != nextPath) {
        handler.refreshArtworkForSong(currentSongId);
      }
    }
  });

  final initialMetadata = ref.read(customSongMetadataProvider).value;
  if (initialMetadata != null) {
    handler.updateQueueMetadata(initialMetadata);
  }
  ref.listen<AsyncValue<Map<int, SongMetadataOverride>>>(
    customSongMetadataProvider,
    (_, next) {
      final nextMap = next.value;
      if (nextMap != null) {
        handler.updateQueueMetadata(nextMap);
      }
    },
  );

  return PlayerRepositoryImpl(handler);
});

class PlayerController extends Notifier<PlayerStateEntity> {
  StreamSubscription<PlayerStateEntity>? _subscription;

  @override
  PlayerStateEntity build() {
    final repo = ref.watch(playerRepositoryProvider);
    _subscription?.cancel();
    _subscription = repo.stateStream.listen((nextState) {
      state = nextState;
    });
    ref.onDispose(() {
      _subscription?.cancel();
    });
    return repo.currentState;
  }

  Future<void> playQueue(
    List<SongEntity> songs,
    int initialIndex, {
    int? sourcePlaylistId,
  }) {
    return ref.read(playerRepositoryProvider).setQueueAndPlay(
          songs,
          initialIndex,
          sourcePlaylistId: sourcePlaylistId,
        );
  }

  Future<void> togglePlayPause() {
    return ref.read(playerRepositoryProvider).togglePlayPause();
  }

  Future<void> seek(Duration position) {
    return ref.read(playerRepositoryProvider).seek(position);
  }

  Future<void> skipToNext() {
    return ref.read(playerRepositoryProvider).skipToNext();
  }

  Future<void> skipToPrevious() {
    return ref.read(playerRepositoryProvider).skipToPrevious();
  }

  Future<void> toggleShuffle() {
    return ref.read(playerRepositoryProvider).toggleShuffle();
  }

  Future<void> cycleRepeatMode() {
    return ref.read(playerRepositoryProvider).cycleRepeatMode();
  }

  Future<void> handleSongDeleted(int songId) {
    return ref.read(playerRepositoryProvider).handleSongDeleted(songId);
  }
}

final playerControllerProvider =
    NotifierProvider<PlayerController, PlayerStateEntity>(PlayerController.new);

final playerPositionStreamProvider = StreamProvider<Duration>((ref) {
  return ref.watch(playerRepositoryProvider).positionStream;
});
