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
  Future<List<SongEntity>> getAllSongs() async {
    final models = await _localDataSource.fetchLocalSongs();
    return models.map(SongMapper.fromPlugin).toList();
  }
}
