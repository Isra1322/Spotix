import '../../domain/entities/play_stat_entity.dart';
import '../../domain/entities/playlist_entity.dart';
import '../../domain/entities/song_metadata_override.dart';
import '../../domain/repositories/library_repository.dart';
import '../datasources/library_local_datasource.dart';

class LibraryRepositoryImpl implements LibraryRepository {
  LibraryRepositoryImpl(this._localDataSource);

  final LibraryLocalDataSource _localDataSource;

  @override
  Future<Set<int>> getFavoriteSongIds() =>
      _localDataSource.getFavoriteSongIds();

  @override
  Future<bool> toggleFavorite(int songId) =>
      _localDataSource.toggleFavorite(songId);

  @override
  Future<List<PlaylistEntity>> getPlaylists() =>
      _localDataSource.getPlaylists();

  @override
  Future<PlaylistEntity> createPlaylist(String name) =>
      _localDataSource.createPlaylist(name);

  @override
  Future<void> renamePlaylist(int playlistId, String newName) =>
      _localDataSource.renamePlaylist(playlistId, newName);

  @override
  Future<void> deletePlaylist(int playlistId) =>
      _localDataSource.deletePlaylist(playlistId);

  @override
  Future<List<int>> getPlaylistSongIds(int playlistId) =>
      _localDataSource.getPlaylistSongIds(playlistId);

  @override
  Future<void> addSongToPlaylist(int playlistId, int songId) =>
      _localDataSource.addSongToPlaylist(playlistId, songId);

  @override
  Future<void> removeSongFromPlaylist(int playlistId, int songId) =>
      _localDataSource.removeSongFromPlaylist(playlistId, songId);

  @override
  Future<void> recordPlay(int songId) => _localDataSource.recordPlay(songId);

  @override
  Future<List<PlayStatEntity>> getTopPlayedStats({int limit = 50}) =>
      _localDataSource.getTopPlayedStats(limit: limit);

  @override
  Future<void> removeSongReferences(int songId) =>
      _localDataSource.removeSongReferences(songId);

  @override
  Future<Map<int, String>> getCustomArtworks() =>
      _localDataSource.getCustomArtworks();

  @override
  Future<String?> setCustomArtwork(int songId, String sourceImagePath) =>
      _localDataSource.setCustomArtwork(songId, sourceImagePath);

  @override
  Future<void> removeCustomArtwork(int songId) =>
      _localDataSource.removeCustomArtwork(songId);

  @override
  Future<Map<int, SongMetadataOverride>> getCustomSongMetadata() =>
      _localDataSource.getCustomSongMetadata();

  @override
  Future<void> setCustomSongMetadata(int songId, String title, String artist) =>
      _localDataSource.setCustomSongMetadata(songId, title, artist);

  @override
  Future<void> removeCustomSongMetadata(int songId) =>
      _localDataSource.removeCustomSongMetadata(songId);

  @override
  Future<bool> writeAudioTags({
    required int songId,
    required String dataPath,
    String? title,
    String? artist,
    String? coverPath,
  }) =>
      _localDataSource.writeAudioTags(
        songId: songId,
        dataPath: dataPath,
        title: title,
        artist: artist,
        coverPath: coverPath,
      );
}
