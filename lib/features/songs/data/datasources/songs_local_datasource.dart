import 'dart:io';

import 'package:flutter/services.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/repositories/songs_repository.dart';

abstract interface class SongsLocalDataSource {
  Future<AudioPermissionStatus> checkPermissionStatus();
  Future<AudioPermissionStatus> requestPermission();
  Future<List<SongModel>> fetchLocalSongs({
    bool hideShortAndWhatsappAudio = false,
  });
  Future<bool> deleteLocalSong({required int id, required String dataPath});
  Future<bool> shareLocalSongToPackage({
    required int id,
    required String packageName,
    String? text,
  });
}

class SongsLocalDataSourceImpl implements SongsLocalDataSource {
  SongsLocalDataSourceImpl({OnAudioQuery? audioQuery})
      : _audioQuery = audioQuery ?? OnAudioQuery();

  static const MethodChannel _mediaStoreChannel =
      MethodChannel(AppConstants.mediaStoreChannel);
  static const MethodChannel _shareChannel =
      MethodChannel(AppConstants.shareChannel);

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
  Future<List<SongModel>> fetchLocalSongs({
    bool hideShortAndWhatsappAudio = false,
  }) async {
    final songs = await _audioQuery.querySongs(
      sortType: SongSortType.DATE_ADDED,
      orderType: OrderType.DESC_OR_GREATER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );

    // Filter out very short notification/ringtone clips (< 5 seconds) or invalid entries
    return songs.where((s) {
      if (!(s.isMusic ?? true)) return false;
      final durationMs = s.duration ?? 0;
      if (durationMs < 5000) return false;
      if (hideShortAndWhatsappAudio) {
        if (durationMs < 30000) return false;
        final title = s.title.toUpperCase();
        final displayName = s.displayNameWOExt.toUpperCase();
        if (title.startsWith('AUD-') || displayName.startsWith('AUD-')) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Future<bool> deleteLocalSong({
    required int id,
    required String dataPath,
  }) async {
    if (Platform.isAndroid) {
      final deleted = await _mediaStoreChannel.invokeMethod<bool>(
        'deleteAudio',
        <String, dynamic>{
          'id': id,
          'path': dataPath,
        },
      );
      return deleted ?? false;
    }

    if (dataPath.isNotEmpty) {
      final file = File(dataPath);
      if (file.existsSync()) {
        await file.delete();
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> shareLocalSongToPackage({
    required int id,
    required String packageName,
    String? text,
  }) async {
    if (!Platform.isAndroid) return false;
    final launched = await _shareChannel.invokeMethod<bool>(
      'shareAudioToPackage',
      <String, dynamic>{
        'id': id,
        'packageName': packageName,
        'text': text,
      },
    );
    return launched ?? false;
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
