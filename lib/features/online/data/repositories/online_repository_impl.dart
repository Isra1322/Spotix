import '../../../songs/domain/entities/song_entity.dart';
import '../../domain/repositories/online_repository.dart';
import '../datasources/youtube_datasource.dart';
import '../datasources/youtube_download_service.dart';

class OnlineRepositoryImpl implements OnlineRepository {
  OnlineRepositoryImpl(this._datasource, this._downloadService);

  final YoutubeDatasource _datasource;
  final YoutubeDownloadService _downloadService;

  @override
  Future<List<SongEntity>> searchVideos(String query) {
    return _datasource.searchVideos(query);
  }

  @override
  Future<String> getAudioStreamUrl(String videoId) {
    return _datasource.getAudioStreamUrl(videoId);
  }

  @override
  Future<List<String>> getAudioStreamUrls(String videoId) {
    return _datasource.getAudioStreamUrls(videoId);
  }

  @override
  Future<YoutubeDownloadResult> downloadSong(
    SongEntity song, {
    void Function(double? progress)? onProgress,
  }) {
    return _downloadService.downloadAudio(song, onProgress: onProgress);
  }
}
