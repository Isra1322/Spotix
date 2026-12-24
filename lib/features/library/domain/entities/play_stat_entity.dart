import 'package:flutter/foundation.dart';

@immutable
class PlayStatEntity {
  const PlayStatEntity({
    required this.songId,
    required this.playCount,
    required this.lastPlayedAt,
  });

  final int songId;
  final int playCount;
  final DateTime lastPlayedAt;
}
