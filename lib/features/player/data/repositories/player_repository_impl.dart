import '../../../songs/domain/entities/song_entity.dart';
import '../../domain/entities/player_state_entity.dart';
import '../../domain/repositories/player_repository.dart';
import '../datasources/spotix_audio_handler.dart';

class PlayerRepositoryImpl implements PlayerRepository {
  PlayerRepositoryImpl(this._audioHandler);

  final SpotixAudioHandler _audioHandler;

  @override
  Stream<PlayerStateEntity> get stateStream => _audioHandler.playerStateStream;

  @override
  Stream<Duration> get positionStream => _audioHandler.positionStream;

  @override
  PlayerStateEntity get currentState => _audioHandler.currentPlayerState;

  @override
  Future<void> setQueueAndPlay(
    List<SongEntity> songs,
    int initialIndex, {
    int? sourcePlaylistId,
  }) {
    return _audioHandler.setQueueAndPlay(
      songs,
      initialIndex,
      sourcePlaylistId: sourcePlaylistId,
    );
  }

  @override
  Future<void> play() => _audioHandler.play();

  @override
  Future<void> pause() => _audioHandler.pause();

  @override
  Future<void> togglePlayPause() {
    if (_audioHandler.currentPlayerState.isPlaying) {
      return _audioHandler.pause();
    }
    return _audioHandler.play();
  }

  @override
  Future<void> seek(Duration position) => _audioHandler.seek(position);

  @override
  Future<void> skipToNext() => _audioHandler.skipToNext();

  @override
  Future<void> skipToPrevious() => _audioHandler.skipToPrevious();

  @override
  Future<void> toggleShuffle() => _audioHandler.toggleShuffle();

  @override
  Future<void> cycleRepeatMode() => _audioHandler.cycleRepeatMode();

  @override
  Future<void> handleSongDeleted(int songId) =>
      _audioHandler.handleSongDeleted(songId);

  @override
  Future<void> dispose() => _audioHandler.disposeHandler();
}
