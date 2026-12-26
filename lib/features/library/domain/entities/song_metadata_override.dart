import 'package:flutter/foundation.dart';

@immutable
class SongMetadataOverride {
  const SongMetadataOverride({
    required this.title,
    required this.artist,
  });

  final String title;
  final String artist;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SongMetadataOverride &&
        other.title == title &&
        other.artist == artist;
  }

  @override
  int get hashCode => Object.hash(title, artist);
}
