import '../entities/song_entity.dart';

class SearchSongsUseCase {
  const SearchSongsUseCase();

  List<SongEntity> call(List<SongEntity> songs, String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return songs;

    return songs.where((song) {
      return song.title.toLowerCase().contains(normalized) ||
          song.artist.toLowerCase().contains(normalized);
    }).toList();
  }
}
