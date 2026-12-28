import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/database_helper.dart';
import '../../domain/entities/play_stat_entity.dart';
import '../../domain/entities/playlist_entity.dart';
import '../../domain/entities/song_metadata_override.dart';

abstract interface class LibraryLocalDataSource {
  Future<Set<int>> getFavoriteSongIds();
  Future<bool> toggleFavorite(int songId);
  Future<List<PlaylistEntity>> getPlaylists();
  Future<PlaylistEntity> createPlaylist(String name);
  Future<void> renamePlaylist(int playlistId, String newName);
  Future<void> deletePlaylist(int playlistId);
  Future<List<int>> getPlaylistSongIds(int playlistId);
  Future<void> addSongToPlaylist(int playlistId, int songId);
  Future<void> removeSongFromPlaylist(int playlistId, int songId);
  Future<void> recordPlay(int songId);
  Future<List<PlayStatEntity>> getTopPlayedStats({int limit = 50});
  Future<void> removeSongReferences(int songId);
  Future<Map<int, String>> getCustomArtworks();
  Future<String?> setCustomArtwork(int songId, String sourceImagePath);
  Future<void> removeCustomArtwork(int songId);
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

class LibraryLocalDataSourceImpl implements LibraryLocalDataSource {
  LibraryLocalDataSourceImpl({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<Database> get _db => _databaseHelper.database;

  @override
  Future<Set<int>> getFavoriteSongIds() async {
    final db = await _db;
    final rows = await db.query(
      AppConstants.tableFavorites,
      columns: ['song_id'],
      orderBy: 'created_at DESC',
    );
    return rows.map((row) => row['song_id'] as int).toSet();
  }

  @override
  Future<bool> toggleFavorite(int songId) async {
    final db = await _db;
    final existing = await db.query(
      AppConstants.tableFavorites,
      where: 'song_id = ?',
      whereArgs: [songId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      await db.delete(
        AppConstants.tableFavorites,
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      return false;
    }

    await db.insert(
      AppConstants.tableFavorites,
      {
        'song_id': songId,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  @override
  Future<List<PlaylistEntity>> getPlaylists() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.id, p.name, p.created_at, COUNT(ps.song_id) AS song_count
      FROM ${AppConstants.tablePlaylists} p
      LEFT JOIN ${AppConstants.tablePlaylistSongs} ps
        ON p.id = ps.playlist_id
      GROUP BY p.id
      ORDER BY p.created_at DESC
    ''');

    return rows.map((row) {
      return PlaylistEntity(
        id: row['id'] as int,
        name: row['name'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        songCount: (row['song_count'] as int?) ?? 0,
      );
    }).toList();
  }

  @override
  Future<PlaylistEntity> createPlaylist(String name) async {
    final db = await _db;
    final now = DateTime.now();
    final trimmed = name.trim();
    final id = await db.insert(AppConstants.tablePlaylists, {
      'name': trimmed,
      'created_at': now.millisecondsSinceEpoch,
    });

    return PlaylistEntity(
      id: id,
      name: trimmed,
      createdAt: now,
      songCount: 0,
    );
  }

  @override
  Future<void> renamePlaylist(int playlistId, String newName) async {
    final db = await _db;
    await db.update(
      AppConstants.tablePlaylists,
      {'name': newName.trim()},
      where: 'id = ?',
      whereArgs: [playlistId],
    );
  }

  @override
  Future<void> deletePlaylist(int playlistId) async {
    final db = await _db;
    await db.delete(
      AppConstants.tablePlaylists,
      where: 'id = ?',
      whereArgs: [playlistId],
    );
  }

  @override
  Future<List<int>> getPlaylistSongIds(int playlistId) async {
    final db = await _db;
    final rows = await db.query(
      AppConstants.tablePlaylistSongs,
      columns: ['song_id'],
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
      orderBy: 'added_at ASC',
    );
    return rows.map((row) => row['song_id'] as int).toList();
  }

  @override
  Future<void> addSongToPlaylist(int playlistId, int songId) async {
    final db = await _db;
    await db.insert(
      AppConstants.tablePlaylistSongs,
      {
        'playlist_id': playlistId,
        'song_id': songId,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<void> removeSongFromPlaylist(int playlistId, int songId) async {
    final db = await _db;
    await db.delete(
      AppConstants.tablePlaylistSongs,
      where: 'playlist_id = ? AND song_id = ?',
      whereArgs: [playlistId, songId],
    );
  }

  @override
  Future<void> recordPlay(int songId) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.rawInsert('''
      INSERT INTO ${AppConstants.tablePlayStats} (song_id, play_count, last_played_at)
      VALUES (?, 1, ?)
      ON CONFLICT(song_id) DO UPDATE SET
        play_count = play_count + 1,
        last_played_at = excluded.last_played_at
    ''', [songId, now]);
  }

  @override
  Future<List<PlayStatEntity>> getTopPlayedStats({int limit = 50}) async {
    final db = await _db;
    final rows = await db.query(
      AppConstants.tablePlayStats,
      orderBy: 'play_count DESC, last_played_at DESC',
      limit: limit,
    );

    return rows.map((row) {
      return PlayStatEntity(
        songId: row['song_id'] as int,
        playCount: row['play_count'] as int,
        lastPlayedAt:
            DateTime.fromMillisecondsSinceEpoch(row['last_played_at'] as int),
      );
    }).toList();
  }

  @override
  Future<void> removeSongReferences(int songId) async {
    await removeCustomArtwork(songId);
    await removeCustomSongMetadata(songId);
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        AppConstants.tableFavorites,
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      await txn.delete(
        AppConstants.tablePlaylistSongs,
        where: 'song_id = ?',
        whereArgs: [songId],
      );
      await txn.delete(
        AppConstants.tablePlayStats,
        where: 'song_id = ?',
        whereArgs: [songId],
      );
    });
  }

  @override
  Future<Map<int, String>> getCustomArtworks() async {
    final db = await _db;
    final rows = await db.query(AppConstants.tableCustomArtworks);
    final result = <int, String>{};
    for (final row in rows) {
      final songId = row['song_id'] as int;
      final imagePath = row['image_path'] as String;
      if (File(imagePath).existsSync()) {
        result[songId] = imagePath;
      }
    }
    return result;
  }

  @override
  Future<String?> setCustomArtwork(int songId, String sourceImagePath) async {
    final sourceFile = File(sourceImagePath);
    if (!sourceFile.existsSync()) return null;

    final docsDir = await getApplicationDocumentsDirectory();
    final artworkDir = Directory(p.join(docsDir.path, 'custom_artworks'));
    if (!artworkDir.existsSync()) {
      await artworkDir.create(recursive: true);
    }

    final targetPath = p.join(artworkDir.path, 'artwork_$songId.jpg');
    await sourceFile.copy(targetPath);

    final db = await _db;
    await db.insert(
      AppConstants.tableCustomArtworks,
      {'song_id': songId, 'image_path': targetPath},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return targetPath;
  }

  @override
  Future<void> removeCustomArtwork(int songId) async {
    final db = await _db;
    final rows = await db.query(
      AppConstants.tableCustomArtworks,
      columns: ['image_path'],
      where: 'song_id = ?',
      whereArgs: [songId],
      limit: 1,
    );

    if (rows.isNotEmpty) {
      final imagePath = rows.first['image_path'] as String?;
      if (imagePath != null && File(imagePath).existsSync()) {
        try {
          await File(imagePath).delete();
        } catch (_) {}
      }
    } else {
      final docsDir = await getApplicationDocumentsDirectory();
      final fallbackFile = File(
        p.join(docsDir.path, 'custom_artworks', 'artwork_$songId.jpg'),
      );
      if (fallbackFile.existsSync()) {
        try {
          await fallbackFile.delete();
        } catch (_) {}
      }
    }

    await db.delete(
      AppConstants.tableCustomArtworks,
      where: 'song_id = ?',
      whereArgs: [songId],
    );
  }

  @override
  Future<Map<int, SongMetadataOverride>> getCustomSongMetadata() async {
    final db = await _db;
    final rows = await db.query(AppConstants.tableCustomSongMetadata);
    return {
      for (final row in rows)
        row['song_id'] as int: SongMetadataOverride(
          title: row['title'] as String,
          artist: row['artist'] as String,
        ),
    };
  }

  @override
  Future<void> setCustomSongMetadata(
    int songId,
    String title,
    String artist,
  ) async {
    final db = await _db;
    await db.insert(
      AppConstants.tableCustomSongMetadata,
      {
        'song_id': songId,
        'title': title.trim(),
        'artist': artist.trim(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> removeCustomSongMetadata(int songId) async {
    final db = await _db;
    await db.delete(
      AppConstants.tableCustomSongMetadata,
      where: 'song_id = ?',
      whereArgs: [songId],
    );
  }

  @override
  Future<bool> writeAudioTags({
    required int songId,
    required String dataPath,
    String? title,
    String? artist,
    String? coverPath,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      const channel = MethodChannel(AppConstants.mediaStoreChannel);
      final ok = await channel.invokeMethod<bool>(
        'writeAudioTags',
        <String, dynamic>{
          'songId': songId,
          if (dataPath.isNotEmpty) 'path': dataPath,
          'title': ?title,
          'artist': ?artist,
          'coverPath': ?coverPath,
        },
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('Spotix writeAudioTags failed (songId=$songId): $e');
      return false;
    }
  }
}
