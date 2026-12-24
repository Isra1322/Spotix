import 'package:flutter/foundation.dart';

@immutable
class PlaylistEntity {
  const PlaylistEntity({
    required this.id,
    required this.name,
    required this.createdAt,
    this.songCount = 0,
  });

  final int id;
  final String name;
  final DateTime createdAt;
  final int songCount;

  PlaylistEntity copyWith({
    int? id,
    String? name,
    DateTime? createdAt,
    int? songCount,
  }) {
    return PlaylistEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      songCount: songCount ?? this.songCount,
    );
  }
}
