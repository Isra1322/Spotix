import 'package:on_audio_query/on_audio_query.dart' as oaq;

import '../../domain/entities/song_entity.dart';

class SongMapper {
  SongMapper._();

  static SongEntity fromPlugin(oaq.SongModel model) {
    final rawTitle = model.title.trim();
    final rawDisplay = model.displayNameWOExt.trim();
    var title = rawTitle.isNotEmpty ? rawTitle : rawDisplay;

    final trimmedArtist = model.artist?.trim() ?? '';
    final isUnknownArtist = trimmedArtist.isEmpty ||
        trimmedArtist.toLowerCase() == '<unknown>' ||
        trimmedArtist.toLowerCase() == 'artista desconocido';

    var artist = 'Artista desconocido';
    if (isUnknownArtist) {
      final candidate = title.contains(' - ') ? title : rawDisplay;
      final dashIndex = candidate.indexOf(' - ');
      if (dashIndex > 0) {
        final left = candidate.substring(0, dashIndex).trim();
        final right = candidate.substring(dashIndex + 3).trim();
        if (left.isNotEmpty && right.isNotEmpty) {
          artist = left;
          title = right;
        }
      }
    } else {
      artist = trimmedArtist;
    }

    final rawAlbum = model.album;
    final album = (rawAlbum == null || rawAlbum.trim().isEmpty)
        ? 'Álbum desconocido'
        : rawAlbum;

    return SongEntity(
      id: model.id,
      title: title,
      artist: artist,
      album: album,
      durationMs: model.duration ?? 0,
      uri: model.uri ?? model.data,
      dataPath: model.data,
      dateAdded: model.dateAdded,
    );
  }
}
