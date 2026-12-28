import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../songs/domain/entities/song_entity.dart';
import 'youtube_datasource.dart';

typedef DownloadProgressCallback = void Function(double? progress);

class YoutubeDownloadResult {
  const YoutubeDownloadResult({
    required this.savedLocation,
    required this.fileName,
    required this.cleanTitle,
    required this.cleanArtist,
    this.songId,
    this.thumbnailTempPath,
  });

  final String savedLocation;
  final String fileName;
  final String cleanTitle;
  final String cleanArtist;
  final int? songId;
  final String? thumbnailTempPath;
}

abstract interface class YoutubeDownloadService {
  Future<YoutubeDownloadResult> downloadAudio(
    SongEntity song, {
    DownloadProgressCallback? onProgress,
  });
  void dispose();
}

class YoutubeDownloadServiceImpl implements YoutubeDownloadService {
  YoutubeDownloadServiceImpl(
    this._youtubeDatasource, {
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const MethodChannel _mediaStoreChannel =
      MethodChannel(AppConstants.mediaStoreChannel);

  static const int _parallelChunks = 4;
  static const int _minChunkedSizeBytes = 512 * 1024;
  static const int _progressThrottleMs = 120;

  final YoutubeDatasource _youtubeDatasource;
  final http.Client _http;

  ({String title, String artist}) _cleanTrackMetadata(
    String rawTitle,
    String rawAuthor,
  ) {
    var artist = rawAuthor
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(
          RegExp(r'\s*(?:VEVO|Official|Oficial)$', caseSensitive: false),
          '',
        )
        .trim();
    if (artist.isEmpty) artist = rawAuthor.trim();
    if (artist.isEmpty) artist = 'Desconocido';

    // Remove common YouTube suffixes like (Official Video), [Letra], (Sold Out ...), etc.
    var title = rawTitle
        .replaceAll(
          RegExp(
            r'\s*[\(\[]\s*(?:official\s*(?:music\s*)?video|video\s*oficial|official\s*audio|audio\s*oficial|audio|lyrics?|lyric\s*video|letra|en\s*vivo|live|hd|4k|hq|visualizer|remastered|sold\s*out[^)\]]*)\s*[\)\]]',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    // Normalize en-dash / em-dash separators when surrounded by spaces
    title = title.replaceAll(RegExp(r'\s+[–—]\s+'), ' - ');

    final dashIndex = title.indexOf(' - ');
    if (dashIndex > 0) {
      final left = title.substring(0, dashIndex).trim();
      final right = title.substring(dashIndex + 3).trim();
      if (left.isNotEmpty && right.isNotEmpty) {
        artist = left;
        title = right;
      }
    }

    if (title.isEmpty) {
      title = rawTitle.trim();
    }

    return (title: title, artist: artist);
  }

  String _sanitizePart(String input, {required String fallback}) {
    final cleaned = input
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return fallback;
    return cleaned.length > 80 ? cleaned.substring(0, 80).trim() : cleaned;
  }

  ({String ext, String mimeType}) _detectAudioFormat(
    String url,
    String? contentTypeHeader,
  ) {
    final lowerType = (contentTypeHeader ?? '').toLowerCase();
    final lowerUrl = url.toLowerCase();

    if (lowerType.contains('webm') ||
        lowerType.contains('opus') ||
        lowerUrl.contains('mime=audio%2fwebm') ||
        lowerUrl.contains('mime=audio/webm')) {
      return (ext: 'webm', mimeType: 'audio/webm');
    }
    return (ext: 'm4a', mimeType: 'audio/mp4');
  }

  int? _parseTotalBytesFromContentRange(String? contentRange) {
    if (contentRange == null) return null;
    final slashIndex = contentRange.lastIndexOf('/');
    if (slashIndex == -1 || slashIndex == contentRange.length - 1) {
      return null;
    }
    final totalStr = contentRange.substring(slashIndex + 1).trim();
    if (totalStr == '*') return null;
    return int.tryParse(totalStr);
  }

  Future<String?> _downloadThumbnailTemp(
    String? thumbnailUrl,
    String videoId,
    Directory tempDir,
  ) async {
    if (thumbnailUrl == null || thumbnailUrl.trim().isEmpty) return null;
    final uri = Uri.tryParse(thumbnailUrl.trim());
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;

    try {
      final response =
          await _http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final thumbFile = File(
          p.join(tempDir.path, 'spotix_thumb_$videoId.jpg'),
        );
        await thumbFile.writeAsBytes(response.bodyBytes, flush: true);
        return thumbFile.path;
      }
    } catch (e) {
      debugPrint('Spotix thumbnail download skipped ($videoId): $e');
    }
    return null;
  }

  @override
  Future<YoutubeDownloadResult> downloadAudio(
    SongEntity song, {
    DownloadProgressCallback? onProgress,
  }) async {
    final videoId = song.youtubeVideoId?.trim();
    if (videoId == null || videoId.isEmpty) {
      throw Exception('Esta canción no tiene un ID válido de YouTube.');
    }

    final urls = await _youtubeDatasource.getAudioStreamUrls(videoId);
    if (urls.isEmpty) {
      throw Exception('No se encontraron enlaces de descarga para esta canción.');
    }

    final cleaned = _cleanTrackMetadata(song.title, song.artist);
    final safeArtist = _sanitizePart(cleaned.artist, fallback: 'Desconocido');
    final safeTitle = _sanitizePart(cleaned.title, fallback: videoId);
    final tempDir = await getTemporaryDirectory();

    Object? lastError;

    for (final rawUrl in urls) {
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || !uri.hasScheme || !uri.hasAuthority) continue;

      File? tempFile;

      try {
        final probeReq = http.Request('GET', uri)
          ..headers['Range'] = 'bytes=0-0';
        final probeRes = await _http.send(probeReq);
        await probeRes.stream.drain<void>();

        if (probeRes.statusCode >= 400) {
          lastError = Exception('HTTP ${probeRes.statusCode}');
          debugPrint(
            'Spotix Download retry ($videoId): HTTP ${probeRes.statusCode} -> $rawUrl',
          );
          continue;
        }

        final format = _detectAudioFormat(
          rawUrl,
          probeRes.headers['content-type'],
        );
        final fileName = '$safeArtist - $safeTitle.${format.ext}';

        final publicFile = File('/storage/emulated/0/Music/Spotix/$fileName');
        if (publicFile.existsSync()) {
          final thumbPath = await _downloadThumbnailTemp(
            song.thumbnailUrl,
            videoId,
            tempDir,
          );
          onProgress?.call(1.0);
          return YoutubeDownloadResult(
            savedLocation: 'Music/Spotix',
            fileName: fileName,
            cleanTitle: cleaned.title,
            cleanArtist: cleaned.artist,
            thumbnailTempPath: thumbPath,
          );
        }

        tempFile = File(
          p.join(tempDir.path, 'spotix_dl_$videoId.${format.ext}'),
        );
        if (tempFile.existsSync()) {
          await tempFile.delete();
        }

        final totalBytes = _parseTotalBytesFromContentRange(
          probeRes.headers['content-range'],
        );
        final supportsRanges =
            probeRes.statusCode == 206 &&
            totalBytes != null &&
            totalBytes > _minChunkedSizeBytes;

        var downloadedOk = false;
        if (supportsRanges) {
          downloadedOk = await _downloadInParallelChunks(
            uri: uri,
            videoId: videoId,
            totalBytes: totalBytes,
            tempDir: tempDir,
            destFile: tempFile,
            onProgress: onProgress,
          );
        }

        if (!downloadedOk) {
          await _downloadSequentially(
            uri: uri,
            destFile: tempFile,
            onProgress: onProgress,
          );
        }

        if (!tempFile.existsSync() || tempFile.lengthSync() == 0) {
          lastError = Exception('El archivo descargado está vacío.');
          continue;
        }

        // Download thumbnail, embed tags into tempFile, then save to MediaStore
        final thumbPath = await _downloadThumbnailTemp(
          song.thumbnailUrl,
          videoId,
          tempDir,
        );

        if (Platform.isAndroid) {
          try {
            await _mediaStoreChannel.invokeMethod<bool>(
              'writeAudioTags',
              <String, dynamic>{
                'path': tempFile.path,
                'title': cleaned.title,
                'artist': cleaned.artist,
                'coverPath': ?thumbPath,
              },
            );
          } catch (e) {
            debugPrint('Spotix writeAudioTags skipped ($videoId): $e');
          }
        }

        final saved = await _saveToDeviceLibrary(
          tempFile: tempFile,
          fileName: fileName,
          title: cleaned.title,
          artist: cleaned.artist,
          mimeType: format.mimeType,
        );

        onProgress?.call(1.0);
        return YoutubeDownloadResult(
          savedLocation: saved.location,
          fileName: fileName,
          cleanTitle: cleaned.title,
          cleanArtist: cleaned.artist,
          songId: saved.songId,
          thumbnailTempPath: thumbPath,
        );
      } catch (e) {
        lastError = e;
        debugPrint('Spotix Download retry ($videoId): $e');
      } finally {
        if (tempFile != null && tempFile.existsSync()) {
          try {
            await tempFile.delete();
          } catch (_) {}
        }
      }
    }

    throw Exception(
      'No se pudo descargar esta canción. Prueba otra versión ($lastError).',
    );
  }

  Future<bool> _downloadInParallelChunks({
    required Uri uri,
    required String videoId,
    required int totalBytes,
    required Directory tempDir,
    required File destFile,
    DownloadProgressCallback? onProgress,
  }) async {
    final chunkSize = (totalBytes / _parallelChunks).ceil();
    final partFiles = List<File>.generate(
      _parallelChunks,
      (i) => File(p.join(tempDir.path, 'spotix_part_${videoId}_$i.tmp')),
    );
    final chunkReceived = List<int>.filled(_parallelChunks, 0);
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

    onProgress?.call(0.0);

    void maybeEmitProgress() {
      final now = DateTime.now();
      if (now.difference(lastEmit).inMilliseconds < _progressThrottleMs) {
        return;
      }
      lastEmit = now;
      final sum = chunkReceived.fold<int>(0, (a, b) => a + b);
      onProgress?.call((sum / totalBytes).clamp(0.0, 0.98));
    }

    try {
      await Future.wait(
        List.generate(_parallelChunks, (index) async {
          final start = index * chunkSize;
          if (start >= totalBytes) return;
          final end = ((index + 1) * chunkSize - 1).clamp(start, totalBytes - 1);

          final req = http.Request('GET', uri)
            ..headers['Range'] = 'bytes=$start-$end';
          final res = await _http.send(req);

          if (res.statusCode != 206 && res.statusCode != 200) {
            await res.stream.drain<void>();
            throw HttpException('Chunk $index HTTP ${res.statusCode}');
          }

          final partFile = partFiles[index];
          if (partFile.existsSync()) {
            await partFile.delete();
          }
          final sink = partFile.openWrite();
          try {
            await for (final data in res.stream) {
              sink.add(data);
              chunkReceived[index] += data.length;
              maybeEmitProgress();
            }
            await sink.flush();
          } finally {
            await sink.close();
          }
        }),
      );

      final outSink = destFile.openWrite();
      try {
        for (final partFile in partFiles) {
          if (partFile.existsSync()) {
            await outSink.addStream(partFile.openRead());
          }
        }
        await outSink.flush();
      } finally {
        await outSink.close();
      }

      onProgress?.call(0.99);
      return true;
    } catch (e) {
      debugPrint(
        'Spotix parallel download fallback to sequential ($videoId): $e',
      );
      if (destFile.existsSync()) {
        try {
          await destFile.delete();
        } catch (_) {}
      }
      return false;
    } finally {
      for (final partFile in partFiles) {
        if (partFile.existsSync()) {
          try {
            await partFile.delete();
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _downloadSequentially({
    required Uri uri,
    required File destFile,
    DownloadProgressCallback? onProgress,
  }) async {
    final request = http.Request('GET', uri);
    final streamedResponse = await _http.send(request);

    if (streamedResponse.statusCode < 200 ||
        streamedResponse.statusCode >= 300) {
      await streamedResponse.stream.drain<void>();
      throw HttpException('HTTP ${streamedResponse.statusCode}');
    }

    final sink = destFile.openWrite();
    final totalBytes = streamedResponse.contentLength ?? 0;
    var receivedBytes = 0;
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

    if (totalBytes <= 0) {
      onProgress?.call(null);
    } else {
      onProgress?.call(0.0);
    }

    try {
      await for (final chunk in streamedResponse.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          final now = DateTime.now();
          if (now.difference(lastEmit).inMilliseconds >= _progressThrottleMs) {
            lastEmit = now;
            onProgress?.call((receivedBytes / totalBytes).clamp(0.0, 0.99));
          }
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  Future<({String location, int? songId})> _saveToDeviceLibrary({
    required File tempFile,
    required String fileName,
    required String title,
    required String artist,
    required String mimeType,
  }) async {
    if (Platform.isAndroid) {
      try {
        final rawResult = await _mediaStoreChannel.invokeMethod<dynamic>(
          'saveAudioToMusic',
          <String, dynamic>{
            'tempPath': tempFile.path,
            'fileName': fileName,
            'title': title,
            'artist': artist,
            'mimeType': mimeType,
          },
        );
        if (rawResult is Map) {
          final songId = (rawResult['songId'] as num?)?.toInt();
          return (location: 'Music/Spotix', songId: songId);
        }
        return (location: 'Music/Spotix', songId: null);
      } catch (e) {
        debugPrint('Spotix saveAudioToMusic fallback: $e');
      }
    }

    final baseDir =
        await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final fallbackDir = Directory(p.join(baseDir.path, 'Spotix'));
    if (!fallbackDir.existsSync()) {
      await fallbackDir.create(recursive: true);
    }
    final destFile = File(p.join(fallbackDir.path, fileName));
    await tempFile.copy(destFile.path);

    if (Platform.isAndroid) {
      try {
        await _mediaStoreChannel.invokeMethod<bool>(
          'scanFile',
          <String, dynamic>{'path': destFile.path},
        );
      } catch (_) {}
    }

    return (location: destFile.path, songId: null);
  }

  @override
  void dispose() {
    _http.close();
  }
}
