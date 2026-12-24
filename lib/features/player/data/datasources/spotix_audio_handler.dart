import 'dart:async';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../domain/entities/player_state_entity.dart';

typedef OnSongPlayCounted = Future<void> Function(int songId);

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

  final AudioPlayer _player;
  final OnAudioQuery _audioQuery;

  OnSongPlayCounted? onSongPlayCounted;

  final _stateController = StreamController<PlayerStateEntity>.broadcast();
  PlayerStateEntity _state = const PlayerStateEntity();

  int? _trackedSongId;
  bool _hasCountedCurrentPlay = false;
  DateTime? _playSegmentStartedAt;
  Duration _accumulatedPlayDuration = Duration.zero;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  Stream<PlayerStateEntity> get playerStateStream => _stateController.stream;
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
      _player.positionStream.listen((position) {
        _checkPlayCountThreshold();
        _emitState(_state.copyWith(position: position));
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

  Future<void> _onTrackChanged(int index) async {
    final song = _state.queue[index];
    if (_trackedSongId != song.id) {
      _trackedSongId = song.id;
      _hasCountedCurrentPlay = false;
      _accumulatedPlayDuration = Duration.zero;
      _playSegmentStartedAt = _player.playing ? DateTime.now() : null;
    }

    final item = _songToMediaItem(song);
    mediaItem.add(item);

    _emitState(
      _state.copyWith(
        currentIndex: index,
        duration: song.duration,
        position: Duration.zero,
      ),
    );

    await _updateDominantColor(song.id);
  }

  Future<void> _updateDominantColor(int songId) async {
    try {
      final Uint8List? bytes = await _audioQuery.queryArtwork(
        songId,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: 180,
      );

      if (bytes == null || bytes.isEmpty) {
        _emitState(_state.copyWith(dominantColor: AppColors.surfaceElevated));
        return;
      }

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
      _emitState(_state.copyWith(dominantColor: AppColors.surfaceElevated));
    }
  }

  MediaItem _songToMediaItem(SongEntity song) {
    return MediaItem(
      id: song.id.toString(),
      title: song.title,
      artist: song.artist,
      album: song.album,
      duration: song.duration,
    );
  }

  void _broadcastAudioServiceState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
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

  Future<void> setQueueAndPlay(List<SongEntity> songs, int initialIndex) async {
    if (songs.isEmpty || initialIndex < 0 || initialIndex >= songs.length) {
      return;
    }

    final mediaItems = songs.map(_songToMediaItem).toList();
    queue.add(mediaItems);

    _trackedSongId = null;
    _hasCountedCurrentPlay = false;
    _accumulatedPlayDuration = Duration.zero;
    _playSegmentStartedAt = null;

    _emitState(
      _state.copyWith(
        queue: List.unmodifiable(songs),
        currentIndex: initialIndex,
        duration: songs[initialIndex].duration,
        position: Duration.zero,
      ),
    );

    final sources = songs.asMap().entries.map((entry) {
      final song = entry.value;
      final item = mediaItems[entry.key];
      final uri = song.uri.isNotEmpty
          ? Uri.parse(song.uri)
          : Uri.file(song.dataPath);
      return AudioSource.uri(uri, tag: item);
    }).toList();

    await _player.setAudioSources(sources, initialIndex: initialIndex);
    await _onTrackChanged(initialIndex);
    await _player.play();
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
      if (!_player.playing) await _player.play();
    } else if (_state.queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
      await _player.play();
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
      if (!_player.playing) await _player.play();
    } else if (_state.queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: _state.queue.length - 1);
      await _player.play();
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
