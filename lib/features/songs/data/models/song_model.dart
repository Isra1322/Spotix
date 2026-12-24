import 'package:on_audio_query/on_audio_query.dart' as oaq;

import '../../domain/entities/song_entity.dart';

class SongMapper {
  SongMapper._();

  static SongEntity fromPlugin(oaq.SongModel model) {
    final rawArtist = model.artist;
    final artist = (rawArtist == null ||
            rawArtist.trim().isEmpty ||
            rawArtist == '<unknown>')
        ? 'Artista desconocido'
        : rawArtist;

    final rawAlbum = model.album;
    final album = (rawAlbum == null || rawAlbum.trim().isEmpty)
        ? 'Álbum desconocido'
        : rawAlbum;

    return SongEntity(
      id: model.id,
      title: model.title.trim().isEmpty ? model.displayNameWOExt : model.title,
      artist: artist,
      album: album,
      durationMs: model.duration ?? 0,
      uri: model.uri ?? model.data,
      dataPath: model.data,
      dateAdded: model.dateAdded,
    );
  }
}
