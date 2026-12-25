import '../../domain/entities/song_entity.dart';
import '../../domain/repositories/songs_repository.dart';
import '../datasources/songs_local_datasource.dart';
import '../models/song_model.dart';

class SongsRepositoryImpl implements SongsRepository {
  SongsRepositoryImpl(this._localDataSource);

  final SongsLocalDataSource _localDataSource;

  @override
  Future<AudioPermissionStatus> checkPermissionStatus() {
    return _localDataSource.checkPermissionStatus();
  }

  @override
  Future<AudioPermissionStatus> requestPermission() {
    return _localDataSource.requestPermission();
  }

  @override
  Future<List<SongEntity>> getAllSongs({
    bool hideShortAndWhatsappAudio = false,
  }) async {
    final models = await _localDataSource.fetchLocalSongs(
      hideShortAndWhatsappAudio: hideShortAndWhatsappAudio,
    );
    return models.map(SongMapper.fromPlugin).toList();
  }

  @override
  Future<bool> deleteSong(SongEntity song) {
    return _localDataSource.deleteLocalSong(
      id: song.id,
      dataPath: song.dataPath,
    );
  }

  @override
  Future<bool> shareSongToApp(SongEntity song, String packageName) {
    return _localDataSource.shareLocalSongToPackage(
      id: song.id,
      packageName: packageName,
      text: '${song.title} - ${song.artist}',
    );
  }
}
