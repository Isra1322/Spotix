import 'dart:io';

import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/repositories/songs_repository.dart';

abstract interface class SongsLocalDataSource {
  Future<AudioPermissionStatus> checkPermissionStatus();
  Future<AudioPermissionStatus> requestPermission();
  Future<List<SongModel>> fetchLocalSongs();
}

class SongsLocalDataSourceImpl implements SongsLocalDataSource {
  SongsLocalDataSourceImpl({OnAudioQuery? audioQuery})
      : _audioQuery = audioQuery ?? OnAudioQuery();

  final OnAudioQuery _audioQuery;

  @override
  Future<AudioPermissionStatus> checkPermissionStatus() async {
    if (Platform.isIOS) {
      final status = await Permission.mediaLibrary.status;
      return _mapStatus(status);
    }

    if (Platform.isAndroid) {
      // On Android 13+ Permission.audio applies; on Android <=12 Permission.storage applies.
      final audioStatus = await Permission.audio.status;
      if (audioStatus.isGranted) return AudioPermissionStatus.granted;

      final storageStatus = await Permission.storage.status;
      if (storageStatus.isGranted) return AudioPermissionStatus.granted;

      if (audioStatus.isPermanentlyDenied ||
          storageStatus.isPermanentlyDenied) {
        return AudioPermissionStatus.permanentlyDenied;
      }
      return AudioPermissionStatus.denied;
    }

    final hasPluginPermission = await _audioQuery.permissionsStatus();
    return hasPluginPermission
        ? AudioPermissionStatus.granted
        : AudioPermissionStatus.denied;
  }

  @override
  Future<AudioPermissionStatus> requestPermission() async {
    if (Platform.isIOS) {
      final status = await Permission.mediaLibrary.request();
      return _mapStatus(status);
    }

    if (Platform.isAndroid) {
      final audioStatus = await Permission.audio.request();
      if (audioStatus.isGranted) return AudioPermissionStatus.granted;

      final storageStatus = await Permission.storage.request();
      if (storageStatus.isGranted) return AudioPermissionStatus.granted;

      if (audioStatus.isPermanentlyDenied ||
          storageStatus.isPermanentlyDenied) {
        return AudioPermissionStatus.permanentlyDenied;
      }
      return AudioPermissionStatus.denied;
    }

    final granted = await _audioQuery.permissionsRequest();
    return granted
        ? AudioPermissionStatus.granted
        : AudioPermissionStatus.denied;
  }

  @override
  Future<List<SongModel>> fetchLocalSongs() async {
    final songs = await _audioQuery.querySongs(
      sortType: SongSortType.DATE_ADDED,
      orderType: OrderType.DESC_OR_GREATER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );

    // Filter out very short notification/ringtone clips (< 5 seconds) or invalid entries
    return songs
        .where((s) => (s.isMusic ?? true) && (s.duration ?? 0) >= 5000)
        .toList();
  }

  AudioPermissionStatus _mapStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return AudioPermissionStatus.granted;
    }
    if (status.isPermanentlyDenied) {
      return AudioPermissionStatus.permanentlyDenied;
    }
    return AudioPermissionStatus.denied;
  }
}
