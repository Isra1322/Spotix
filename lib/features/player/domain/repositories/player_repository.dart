import '../../../songs/domain/entities/song_entity.dart';
import '../entities/player_state_entity.dart';

abstract interface class PlayerRepository {
  Stream<PlayerStateEntity> get stateStream;
  Stream<Duration> get positionStream;
  PlayerStateEntity get currentState;

  Future<void> setQueueAndPlay(
    List<SongEntity> songs,
    int initialIndex, {
    int? sourcePlaylistId,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> togglePlayPause();
  Future<void> seek(Duration position);
  Future<void> skipToNext();
  Future<void> skipToPrevious();
  Future<void> toggleShuffle();
  Future<void> cycleRepeatMode();
  Future<void> handleSongDeleted(int songId);
  Future<void> dispose();
}
