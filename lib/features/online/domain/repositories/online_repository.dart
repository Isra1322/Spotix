import '../../../songs/domain/entities/song_entity.dart';
import '../../data/datasources/youtube_download_service.dart';

abstract interface class OnlineRepository {
  Future<List<SongEntity>> searchVideos(String query);
  Future<String> getAudioStreamUrl(String videoId);
  Future<List<String>> getAudioStreamUrls(String videoId);
  Future<YoutubeDownloadResult> downloadSong(
    SongEntity song, {
    void Function(double? progress)? onProgress,
  });
}
