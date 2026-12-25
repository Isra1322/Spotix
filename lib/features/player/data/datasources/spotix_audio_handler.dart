import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../domain/entities/player_state_entity.dart';

typedef OnSongPlayCounted = Future<void> Function(int songId);
typedef OnToggleFavoriteRequested = Future<bool> Function(int songId);

/// Background audio handler integrating `just_audio` with `audio_service`
/// for notification/lock-screen controls, dynamic artwork palette extraction,
/// and 15-second / completion play-count tracking.
class SpotixAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  SpotixAudioHandler({
    AudioPlayer? player,
    OnAudioQuery? audioQuery,
  })  : _player = player ?? AudioPlayer(),
        _audioQuery = audioQuery ?? OnAudioQuery() {
    _initListeners();
  }

  static const String actionToggleFavorite = 'toggle_favorite';
  static const String actionCycleRepeat = 'cycle_repeat';

  final AudioPlayer _player;
  final OnAudioQuery _audioQuery;

  OnSongPlayCounted? onSongPlayCounted;
  OnToggleFavoriteRequested? onToggleFavoriteRequested;

  final _stateController = StreamController<PlayerStateEntity>.broadcast();
  PlayerStateEntity _state = const PlayerStateEntity();

  final Map<int, Uri> _artworkUriCache = {};
  Uri? _fallbackArtworkUri;
  Set<int> _favoriteIds = const {};
  Map<int, String> _customArtworks = const {};
  int? _lastResolvedArtworkSongId;

  int? _trackedSongId;
  bool _hasCountedCurrentPlay = false;
  DateTime? _playSegmentStartedAt;
  Duration _accumulatedPlayDuration = Duration.zero;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  Stream<PlayerStateEntity> get playerStateStream => _stateController.stream;
  Stream<Duration> get positionStream => _player.positionStream;
  PlayerStateEntity get currentPlayerState => _state;

  void _initListeners() {
    _subscriptions.add(
      _player.playbackEventStream.listen(_broadcastAudioServiceState),
    );

    _subscriptions.add(
      _player.playingStream.listen((playing) {
        if (playing) {
          _playSegmentStartedAt ??= DateTime.now();
        } else {
          _flushPlaySegment();
        }
        _emitState(_state.copyWith(isPlaying: playing));
      }),
    );

    _subscriptions.add(
      _player.positionStream.listen((_) {
        _checkPlayCountThreshold();
      }),
    );

    _subscriptions.add(
      _player.durationStream.listen((duration) {
        if (duration != null) {
          _emitState(_state.copyWith(duration: duration));
        }
      }),
    );

    _subscriptions.add(
      _player.currentIndexStream.listen((index) {
        if (index == null || index < 0 || index >= _state.queue.length) return;
        _onTrackChanged(index);
      }),
    );

    _subscriptions.add(
      _player.processingStateStream.listen((processingState) {
        if (processingState == ProcessingState.completed) {
          _markCurrentSongCounted();
        }
      }),
    );

    _subscriptions.add(
      _player.shuffleModeEnabledStream.listen((enabled) {
        _emitState(_state.copyWith(isShuffleEnabled: enabled));
      }),
    );

    _subscriptions.add(
      _player.loopModeStream.listen((loopMode) {
        final mapped = switch (loopMode) {
          LoopMode.off => RepeatModeOption.off,
          LoopMode.all => RepeatModeOption.all,
          LoopMode.one => RepeatModeOption.one,
        };
        _emitState(_state.copyWith(repeatMode: mapped));
        _reBroadcastCurrentState();
      }),
    );
  }

  void _emitState(PlayerStateEntity next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  void _flushPlaySegment() {
    if (_playSegmentStartedAt != null) {
      _accumulatedPlayDuration +=
          DateTime.now().difference(_playSegmentStartedAt!);
      _playSegmentStartedAt = null;
    }
  }

  void _checkPlayCountThreshold() {
    if (_hasCountedCurrentPlay || _trackedSongId == null) return;
    var elapsed = _accumulatedPlayDuration;
    if (_playSegmentStartedAt != null) {
      elapsed += DateTime.now().difference(_playSegmentStartedAt!);
    }
    if (elapsed >= AppConstants.playCountThreshold) {
      _markCurrentSongCounted();
    }
  }

  void _markCurrentSongCounted() {
    if (_hasCountedCurrentPlay || _trackedSongId == null) return;
    _hasCountedCurrentPlay = true;
    final songId = _trackedSongId!;
    onSongPlayCounted?.call(songId);
  }

  void _onTrackChanged(int index) {
    if (index < 0 || index >= _state.queue.length) return;
    final song = _state.queue[index];
    if (_trackedSongId != song.id) {
      _trackedSongId = song.id;
      _hasCountedCurrentPlay = false;
      _accumulatedPlayDuration = Duration.zero;
      _playSegmentStartedAt = _player.playing ? DateTime.now() : null;
    }

    final cachedArtUri = _artworkUriCache[song.id] ?? _fallbackArtworkUri;
    final item = _songToMediaItem(song, artUri: cachedArtUri);
    mediaItem.add(item);

    _emitState(
      _state.copyWith(
        currentIndex: index,
        duration: song.duration,
        position: Duration.zero,
      ),
    );
    _reBroadcastCurrentState();

    unawaited(_resolveArtworkAndPalette(song));
  }

  void updateCustomArtworks(Map<int, String> artworks) {
    _customArtworks = artworks;
  }

  Future<void> refreshArtworkForSong(int songId) async {
    _artworkUriCache.remove(songId);
    if (_lastResolvedArtworkSongId == songId) {
      _lastResolvedArtworkSongId = null;
    }
    final currentSong = _state.currentSong;
    if (currentSong != null && currentSong.id == songId) {
      await _resolveArtworkAndPalette(currentSong, forceRefresh: true);
    }
  }

  Future<void> _resolveArtworkAndPalette(
    SongEntity song, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _lastResolvedArtworkSongId == song.id &&
        _artworkUriCache.containsKey(song.id)) {
      return;
    }
    _lastResolvedArtworkSongId = song.id;

    try {
      Uint8List? bytes;
      final customPath = _customArtworks[song.id];
      if (customPath != null && customPath.isNotEmpty) {
        final customFile = File(customPath);
        if (customFile.existsSync()) {
          bytes = await customFile.readAsBytes();
        }
      }

      bytes ??= await _audioQuery.queryArtwork(
        song.id,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: 512,
      );

      final Uri resolvedUri;
      if (bytes != null && bytes.isNotEmpty) {
        resolvedUri = await _cacheSongArtwork(
          song.id,
          bytes,
          bustCache: forceRefresh,
        );
        unawaited(_extractDominantColor(song.id, bytes));
      } else {
        resolvedUri = await _getOrCreateFallbackArtworkUri();
        if (_state.currentSong?.id == song.id) {
          _emitState(_state.copyWith(dominantColor: AppColors.surfaceElevated));
        }
      }

      _artworkUriCache[song.id] = resolvedUri;

      if (_state.currentSong?.id == song.id) {
        mediaItem.add(_songToMediaItem(song, artUri: resolvedUri));
      }
    } catch (_) {
      final fallback = await _getOrCreateFallbackArtworkUri();
      _artworkUriCache[song.id] = fallback;
      if (_state.currentSong?.id == song.id) {
        mediaItem.add(_songToMediaItem(song, artUri: fallback));
        _emitState(_state.copyWith(dominantColor: AppColors.surfaceElevated));
      }
    }
  }

  Future<Uri> _cacheSongArtwork(
    int songId,
    Uint8List bytes, {
    bool bustCache = false,
  }) async {
    if (!bustCache) {
      final existing = _artworkUriCache[songId];
      if (existing != null && File.fromUri(existing).existsSync()) {
        return existing;
      }
    }

    final dir = await _getArtworkCacheDir();
    final suffix = bustCache ? '_${DateTime.now().millisecondsSinceEpoch}' : '';
    final file = File(p.join(dir.path, 'artwork_$songId$suffix.jpg'));
    await file.writeAsBytes(bytes, flush: true);
    return Uri.file(file.path);
  }

  Future<Uri> _getOrCreateFallbackArtworkUri() async {
    final cached = _fallbackArtworkUri;
    if (cached != null && File.fromUri(cached).existsSync()) {
      return cached;
    }

    final dir = await _getArtworkCacheDir();
    final file = File(p.join(dir.path, 'artwork_fallback.png'));
    if (!file.existsSync()) {
      final bytes = await _generateFallbackArtworkBytes();
      await file.writeAsBytes(bytes, flush: true);
    }

    final uri = Uri.file(file.path);
    _fallbackArtworkUri = uri;
    return uri;
  }

  Future<Directory> _getArtworkCacheDir() async {
    final tempDir = await getTemporaryDirectory();
    final dir = Directory(p.join(tempDir.path, 'spotix_artworks'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Uint8List> _generateFallbackArtworkBytes() async {
    const double size = 320;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    final bgPaint = ui.Paint()
      ..shader = ui.Gradient.linear(
        const ui.Offset(0, 0),
        const ui.Offset(size, size),
        const [Color(0xFF282828), Color(0xFF121212)],
      );
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, size, size), bgPaint);

    // Subtle music note glyph in the center
    final notePaint = ui.Paint()..color = const Color(0xFFB3B3B3);
    canvas.drawCircle(const ui.Offset(128, 212), 26, notePaint);
    canvas.drawRect(const ui.Rect.fromLTWH(144, 102, 10, 110), notePaint);
    canvas.drawRect(const ui.Rect.fromLTWH(144, 102, 58, 20), notePaint);

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _extractDominantColor(int songId, Uint8List bytes) async {
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        MemoryImage(bytes),
        maximumColorCount: 8,
      );

      final color = palette.darkVibrantColor?.color ??
          palette.vibrantColor?.color ??
          palette.dominantColor?.color ??
          AppColors.surfaceElevated;

      if (_state.currentSong?.id == songId) {
        _emitState(_state.copyWith(dominantColor: color));
      }
    } catch (_) {
      if (_state.currentSong?.id == songId) {
        _emitState(_state.copyWith(dominantColor: AppColors.surfaceElevated));
      }
    }
  }

  MediaItem _songToMediaItem(SongEntity song, {Uri? artUri}) {
    return MediaItem(
      id: song.id.toString(),
      title: song.title,
      artist: song.artist,
      album: song.album,
      duration: song.duration,
      artUri: artUri,
    );
  }

  void updateFavoriteIds(Set<int> favoriteIds) {
    final currentSongId = _state.currentSong?.id;
    final prevFav =
        currentSongId != null && _favoriteIds.contains(currentSongId);
    final nextFav =
        currentSongId != null && favoriteIds.contains(currentSongId);
    _favoriteIds = favoriteIds;
    if (prevFav != nextFav) {
      _reBroadcastCurrentState();
    }
  }

  void _reBroadcastCurrentState() {
    _broadcastAudioServiceState(_player.playbackEvent);
  }

  MediaControl _buildFavoriteControl(bool isFavorite) {
    return MediaControl.custom(
      androidIcon: isFavorite
          ? 'drawable/ic_action_favorite_filled'
          : 'drawable/ic_action_favorite_border',
      label: isFavorite ? 'Quitar de favoritos' : 'Añadir a favoritos',
      name: actionToggleFavorite,
    );
  }

  MediaControl _buildRepeatControl(RepeatModeOption repeatMode) {
    return switch (repeatMode) {
      RepeatModeOption.off => MediaControl.custom(
          androidIcon: 'drawable/ic_action_repeat_off',
          label: 'Repetir: desactivado',
          name: actionCycleRepeat,
        ),
      RepeatModeOption.all => MediaControl.custom(
          androidIcon: 'drawable/ic_action_repeat_all',
          label: 'Repetir: todo',
          name: actionCycleRepeat,
        ),
      RepeatModeOption.one => MediaControl.custom(
          androidIcon: 'drawable/ic_action_repeat_one',
          label: 'Repetir: una',
          name: actionCycleRepeat,
        ),
    };
  }

  void _broadcastAudioServiceState(PlaybackEvent event) {
    final playing = _player.playing;
    final currentSongId = _state.currentSong?.id;
    final isFavorite =
        currentSongId != null && _favoriteIds.contains(currentSongId);

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          _buildFavoriteControl(isFavorite),
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          _buildRepeatControl(_state.repeatMode),
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [1, 2, 3],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (name == actionToggleFavorite) {
      final songId = _state.currentSong?.id;
      if (songId == null) return null;
      if (onToggleFavoriteRequested != null) {
        final isNowFav = await onToggleFavoriteRequested!(songId);
        final nextSet = Set<int>.from(_favoriteIds);
        if (isNowFav) {
          nextSet.add(songId);
        } else {
          nextSet.remove(songId);
        }
        _favoriteIds = nextSet;
        _reBroadcastCurrentState();
        return isNowFav;
      }
      return null;
    }

    if (name == actionCycleRepeat) {
      await cycleRepeatMode();
      return null;
    }

    return super.customAction(name, extras);
  }

  bool _isSameQueue(List<SongEntity> next) {
    final current = _state.queue;
    if (current.length != next.length) return false;
    for (var i = 0; i < current.length; i++) {
      if (current[i].id != next[i].id) return false;
    }
    return true;
  }

  Future<void> setQueueAndPlay(
    List<SongEntity> songs,
    int initialIndex, {
    int? sourcePlaylistId,
  }) async {
    if (songs.isEmpty || initialIndex < 0 || initialIndex >= songs.length) {
      return;
    }

    final sameQueue =
        _isSameQueue(songs) && _player.sequence.length == songs.length;

    _trackedSongId = null;
    _hasCountedCurrentPlay = false;
    _accumulatedPlayDuration = Duration.zero;
    _playSegmentStartedAt = null;

    if (sameQueue) {
      _emitState(
        _state.copyWith(
          currentIndex: initialIndex,
          duration: songs[initialIndex].duration,
          position: Duration.zero,
          sourcePlaylistId: sourcePlaylistId,
          clearSourcePlaylist: sourcePlaylistId == null,
        ),
      );
      _onTrackChanged(initialIndex);
      await _player.seek(Duration.zero, index: initialIndex);
      unawaited(_player.play());
      return;
    }

    final mediaItems = songs.map(_songToMediaItem).toList();
    queue.add(mediaItems);

    _emitState(
      _state.copyWith(
        queue: List.unmodifiable(songs),
        currentIndex: initialIndex,
        duration: songs[initialIndex].duration,
        position: Duration.zero,
        sourcePlaylistId: sourcePlaylistId,
        clearSourcePlaylist: sourcePlaylistId == null,
      ),
    );
    _onTrackChanged(initialIndex);

    final sources = songs.asMap().entries.map((entry) {
      final song = entry.value;
      final item = mediaItems[entry.key];
      final uri = song.uri.isNotEmpty
          ? Uri.parse(song.uri)
          : Uri.file(song.dataPath);
      return AudioSource.uri(uri, tag: item);
    }).toList();

    await _player.setAudioSources(
      sources,
      initialIndex: initialIndex,
      initialPosition: Duration.zero,
    );
    unawaited(_player.play());
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
      if (!_player.playing) unawaited(_player.play());
    } else if (_state.queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
      if (!_player.playing) unawaited(_player.play());
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
      return;
    }
    if (_player.hasPrevious) {
      await _player.seekToPrevious();
      if (!_player.playing) unawaited(_player.play());
    } else if (_state.queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: _state.queue.length - 1);
      if (!_player.playing) unawaited(_player.play());
    }
  }

  Future<void> toggleShuffle() async {
    final next = !_player.shuffleModeEnabled;
    if (next) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(next);
  }

  Future<void> cycleRepeatMode() async {
    final nextLoop = switch (_player.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await _player.setLoopMode(nextLoop);
  }

  @override
  Future<void> stop() async {
    _flushPlaySegment();
    await _player.stop();
    await super.stop();
  }

  Future<void> handleSongDeleted(int songId) async {
    final currentQueue = _state.queue;
    if (!currentQueue.any((s) => s.id == songId)) return;

    final wasCurrentSong = _state.currentSong?.id == songId;
    final wasPlaying = _state.isPlaying;
    final currentIdx = _state.currentIndex;
    final remaining = currentQueue.where((s) => s.id != songId).toList();

    if (!wasCurrentSong) return;

    if (remaining.isEmpty) {
      await stop();
      queue.add(const []);
      mediaItem.add(null);
      _trackedSongId = null;
      _hasCountedCurrentPlay = false;
      _accumulatedPlayDuration = Duration.zero;
      _playSegmentStartedAt = null;
      _emitState(const PlayerStateEntity());
      return;
    }

    if (wasPlaying) {
      final nextIndex = currentIdx.clamp(0, remaining.length - 1);
      await setQueueAndPlay(remaining, nextIndex);
    } else {
      await stop();
      queue.add(const []);
      mediaItem.add(null);
      _trackedSongId = null;
      _hasCountedCurrentPlay = false;
      _accumulatedPlayDuration = Duration.zero;
      _playSegmentStartedAt = null;
      _emitState(const PlayerStateEntity());
    }
  }

  Future<void> disposeHandler() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _player.dispose();
    await _stateController.close();
  }
}
