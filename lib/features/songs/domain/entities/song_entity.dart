import 'package:flutter/foundation.dart';

@immutable
class SongEntity {
  const SongEntity({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.uri,
    required this.dataPath,
    this.dateAdded,
    this.isLocal = true,
    this.youtubeVideoId,
    this.thumbnailUrl,
  });

  final int id;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final String uri;
  final String dataPath;
  final int? dateAdded;
  final bool isLocal;
  final String? youtubeVideoId;
  final String? thumbnailUrl;

  Duration get duration => Duration(milliseconds: durationMs);

  SongEntity copyWith({
    String? title,
    String? artist,
    String? album,
  }) {
    return SongEntity(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      durationMs: durationMs,
      uri: uri,
      dataPath: dataPath,
      dateAdded: dateAdded,
      isLocal: isLocal,
      youtubeVideoId: youtubeVideoId,
      thumbnailUrl: thumbnailUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SongEntity &&
        other.id == id &&
        other.isLocal == isLocal &&
        other.youtubeVideoId == youtubeVideoId;
  }

  @override
  int get hashCode => Object.hash(id, isLocal, youtubeVideoId);
}
