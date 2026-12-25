import '../entities/song_entity.dart';

enum AudioPermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}

abstract interface class SongsRepository {
  Future<AudioPermissionStatus> checkPermissionStatus();
  Future<AudioPermissionStatus> requestPermission();
  Future<List<SongEntity>> getAllSongs({
    bool hideShortAndWhatsappAudio = false,
  });
  Future<bool> deleteSong(SongEntity song);
  Future<bool> shareSongToApp(SongEntity song, String packageName);
}
