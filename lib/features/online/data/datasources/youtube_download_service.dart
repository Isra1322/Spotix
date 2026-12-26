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

abstract interface class YoutubeDownloadService {
  Future<String> downloadAudio(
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

  @override
  Future<String> downloadAudio(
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

    final safeArtist = _sanitizePart(song.artist, fallback: 'Desconocido');
    final safeTitle = _sanitizePart(song.title, fallback: videoId);
    final tempDir = await getTemporaryDirectory();

    Object? lastError;

    for (final rawUrl in urls) {
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || !uri.hasScheme || !uri.hasAuthority) continue;

      File? tempFile;

      try {
        // 1. Probe with Range: bytes=0-0 to check range support, total size & mime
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
          onProgress?.call(1.0);
          return 'Music/Spotix';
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

        final savedLocation = await _saveToDeviceLibrary(
          tempFile: tempFile,
          fileName: fileName,
          title: song.title,
          artist: song.artist,
          mimeType: format.mimeType,
        );

        onProgress?.call(1.0);
        return savedLocation;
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

      // Concatenate part files sequentially into destFile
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

  Future<String> _saveToDeviceLibrary({
    required File tempFile,
    required String fileName,
    required String title,
    required String artist,
    required String mimeType,
  }) async {
    if (Platform.isAndroid) {
      try {
        await _mediaStoreChannel.invokeMethod<String>(
          'saveAudioToMusic',
          <String, dynamic>{
            'tempPath': tempFile.path,
            'fileName': fileName,
            'title': title,
            'artist': artist,
            'mimeType': mimeType,
          },
        );
        return 'Music/Spotix';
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

    return destFile.path;
  }

  @override
  void dispose() {
    _http.close();
  }
}
