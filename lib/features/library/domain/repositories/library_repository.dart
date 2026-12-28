import '../entities/play_stat_entity.dart';
import '../entities/playlist_entity.dart';
import '../entities/song_metadata_override.dart';

abstract interface class LibraryRepository {
  // Favorites
  Future<Set<int>> getFavoriteSongIds();
  Future<bool> toggleFavorite(int songId);

  // Playlists CRUD
  Future<List<PlaylistEntity>> getPlaylists();
  Future<PlaylistEntity> createPlaylist(String name);
  Future<void> renamePlaylist(int playlistId, String newName);
  Future<void> deletePlaylist(int playlistId);
  Future<List<int>> getPlaylistSongIds(int playlistId);
  Future<void> addSongToPlaylist(int playlistId, int songId);
  Future<void> removeSongFromPlaylist(int playlistId, int songId);

  // Play stats
  Future<void> recordPlay(int songId);
  Future<List<PlayStatEntity>> getTopPlayedStats({int limit = 50});

  // Cleanup
  Future<void> removeSongReferences(int songId);

  // Custom artworks
  Future<Map<int, String>> getCustomArtworks();
  Future<String?> setCustomArtwork(int songId, String sourceImagePath);
  Future<void> removeCustomArtwork(int songId);

  // Custom song metadata
  Future<Map<int, SongMetadataOverride>> getCustomSongMetadata();
  Future<void> setCustomSongMetadata(int songId, String title, String artist);
  Future<void> removeCustomSongMetadata(int songId);
  Future<bool> writeAudioTags({
    required int songId,
    required String dataPath,
    String? title,
    String? artist,
    String? coverPath,
  });
}
