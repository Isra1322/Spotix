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
  });

  final int id;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final String uri;
  final String dataPath;
  final int? dateAdded;

  Duration get duration => Duration(milliseconds: durationMs);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SongEntity && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
