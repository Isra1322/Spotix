import '../entities/song_entity.dart';

enum AudioPermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}

abstract interface class SongsRepository {
  Future<AudioPermissionStatus> checkPermissionStatus();
  Future<AudioPermissionStatus> requestPermission();
  Future<List<SongEntity>> getAllSongs();
}
