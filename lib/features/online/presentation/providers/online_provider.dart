import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../library/presentation/providers/library_provider.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../../songs/presentation/providers/songs_provider.dart';
import '../../data/datasources/youtube_datasource.dart';
import '../../data/datasources/youtube_download_service.dart';
import '../../data/repositories/online_repository_impl.dart';
import '../../domain/repositories/online_repository.dart';

final youtubeDatasourceProvider = Provider<YoutubeDatasource>((ref) {
  final datasource = YoutubeDatasourceImpl();
  ref.onDispose(datasource.dispose);
  return datasource;
});

final youtubeDownloadServiceProvider = Provider<YoutubeDownloadService>((ref) {
  final service = YoutubeDownloadServiceImpl(
    ref.watch(youtubeDatasourceProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final onlineRepositoryProvider = Provider<OnlineRepository>((ref) {
  return OnlineRepositoryImpl(
    ref.watch(youtubeDatasourceProvider),
    ref.watch(youtubeDownloadServiceProvider),
  );
});

class YoutubeSearchNotifier extends AsyncNotifier<List<SongEntity>> {
  String _lastQuery = '';

  @override
  Future<List<SongEntity>> build() async {
    return const [];
  }

  String get lastQuery => _lastQuery;

  Future<void> search(String query) async {
    final trimmed = query.trim();
    _lastQuery = trimmed;

    if (trimmed.isEmpty) {
      state = const AsyncData([]);
      return;
    }

    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => ref.read(onlineRepositoryProvider).searchVideos(trimmed),
    );
    // Ignore stale responses if the user already started a newer search
    if (_lastQuery == trimmed) {
      state = result;
    }
  }

  void clear() {
    _lastQuery = '';
    state = const AsyncData([]);
  }
}

final youtubeSearchResultsProvider =
    AsyncNotifierProvider<YoutubeSearchNotifier, List<SongEntity>>(
  YoutubeSearchNotifier.new,
);

enum YoutubeDownloadStatus { idle, downloading, completed, failed }

class YoutubeDownloadState {
  const YoutubeDownloadState({
    this.status = YoutubeDownloadStatus.idle,
    this.progress,
    this.savedLocation,
    this.errorMessage,
  });

  final YoutubeDownloadStatus status;
  final double? progress;
  final String? savedLocation;
  final String? errorMessage;
}

class YoutubeDownloadNotifier
    extends Notifier<Map<String, YoutubeDownloadState>> {
  @override
  Map<String, YoutubeDownloadState> build() => const {};

  Future<YoutubeDownloadState> downloadSong(SongEntity song) async {
    final videoId = song.youtubeVideoId?.trim();
    if (videoId == null || videoId.isEmpty) {
      const err = YoutubeDownloadState(
        status: YoutubeDownloadStatus.failed,
        errorMessage: 'ID de video inválido.',
      );
      return err;
    }

    final existing = state[videoId];
    if (existing != null &&
        (existing.status == YoutubeDownloadStatus.downloading ||
            existing.status == YoutubeDownloadStatus.completed)) {
      return existing;
    }

    state = {
      ...state,
      videoId: const YoutubeDownloadState(
        status: YoutubeDownloadStatus.downloading,
        progress: null,
      ),
    };

    try {
      final result = await ref.read(onlineRepositoryProvider).downloadSong(
        song,
        onProgress: (progress) {
          final current = state[videoId];
          if (current?.status != YoutubeDownloadStatus.downloading) return;
          state = {
            ...state,
            videoId: YoutubeDownloadState(
              status: YoutubeDownloadStatus.downloading,
              progress: progress,
            ),
          };
        },
      );

      // Refresh local library so the downloaded song appears immediately
      await ref.read(songsControllerProvider.notifier).refreshSongs();

      // Associate downloaded YouTube thumbnail via customArtworksProvider
      final thumbTempPath = result.thumbnailTempPath;
      if (thumbTempPath != null) {
        try {
          var targetSongId = result.songId;
          if (targetSongId == null) {
            final localSongs =
                ref.read(songsControllerProvider).value?.songs ?? const [];
            final match = localSongs.where((s) {
              if (s.dataPath.endsWith(result.fileName)) return true;
              return s.title.toLowerCase() == result.cleanTitle.toLowerCase() &&
                  s.artist.toLowerCase() == result.cleanArtist.toLowerCase();
            }).firstOrNull;
            targetSongId = match?.id;
          }

          if (targetSongId != null) {
            await ref
                .read(customArtworksProvider.notifier)
                .setCustomArtwork(targetSongId, thumbTempPath);
          }
        } finally {
          final thumbFile = File(thumbTempPath);
          if (thumbFile.existsSync()) {
            try {
              await thumbFile.delete();
            } catch (_) {}
          }
        }
      }

      final doneState = YoutubeDownloadState(
        status: YoutubeDownloadStatus.completed,
        progress: 1.0,
        savedLocation: result.savedLocation,
      );
      state = {...state, videoId: doneState};
      return doneState;
    } catch (e) {
      final failedState = YoutubeDownloadState(
        status: YoutubeDownloadStatus.failed,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      state = {...state, videoId: failedState};
      return failedState;
    }
  }
}

final youtubeDownloadProvider =
    NotifierProvider<YoutubeDownloadNotifier, Map<String, YoutubeDownloadState>>(
  YoutubeDownloadNotifier.new,
);
