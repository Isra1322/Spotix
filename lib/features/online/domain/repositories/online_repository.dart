import '../../../songs/domain/entities/song_entity.dart';

abstract interface class OnlineRepository {
  Future<List<SongEntity>> searchVideos(String query);
  Future<String> getAudioStreamUrl(String videoId);
  Future<List<String>> getAudioStreamUrls(String videoId);
  Future<String> downloadSong(
    SongEntity song, {
    void Function(double? progress)? onProgress,
  });
}
