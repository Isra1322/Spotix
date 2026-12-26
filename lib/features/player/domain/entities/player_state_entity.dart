import 'package:material_ui/material_ui.dart';

import '../../../songs/domain/entities/song_entity.dart';

enum RepeatModeOption {
  off,
  all,
  one,
}

@immutable
class PlayerStateEntity {
  const PlayerStateEntity({
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.isShuffleEnabled = false,
    this.repeatMode = RepeatModeOption.off,
    this.dominantColor = const Color(0xFF282828),
    this.sourcePlaylistId,
    this.isLoadingTrack = false,
  });

  final List<SongEntity> queue;
  final int currentIndex;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final bool isShuffleEnabled;
  final RepeatModeOption repeatMode;
  final Color dominantColor;
  final int? sourcePlaylistId;
  final bool isLoadingTrack;

  SongEntity? get currentSong {
    if (currentIndex < 0 || currentIndex >= queue.length) return null;
    return queue[currentIndex];
  }

  bool get hasTrack => currentSong != null;

  PlayerStateEntity copyWith({
    List<SongEntity>? queue,
    int? currentIndex,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    bool? isShuffleEnabled,
    RepeatModeOption? repeatMode,
    Color? dominantColor,
    int? sourcePlaylistId,
    bool clearSourcePlaylist = false,
    bool? isLoadingTrack,
  }) {
    return PlayerStateEntity(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      dominantColor: dominantColor ?? this.dominantColor,
      sourcePlaylistId: clearSourcePlaylist
          ? null
          : (sourcePlaylistId ?? this.sourcePlaylistId),
      isLoadingTrack: isLoadingTrack ?? this.isLoadingTrack,
    );
  }
}
