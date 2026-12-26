import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../songs/domain/entities/song_entity.dart';

abstract interface class YoutubeDatasource {
  Future<List<SongEntity>> searchVideos(String query);
  Future<String> getAudioStreamUrl(String videoId);
  Future<List<String>> getAudioStreamUrls(String videoId);
  void dispose();
}

class YoutubeDatasourceImpl implements YoutubeDatasource {
  YoutubeDatasourceImpl({YoutubeExplode? youtubeExplode})
      : _yt = youtubeExplode ?? YoutubeExplode();

  static const MethodChannel _newpipeChannel =
      MethodChannel(AppConstants.newpipeChannel);

  final YoutubeExplode _yt;

  @override
  Future<List<SongEntity>> searchVideos(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final results = await _yt.search.search(trimmed);
      return results
          .where((video) => !video.isLive && video.duration != null)
          .map((video) {
        final videoId = video.id.value.trim();
        final thumb = video.thumbnails.highResUrl;
        return SongEntity(
          id: -(videoId.hashCode.abs() + 1),
          title: video.title,
          artist: video.author,
          album: 'YouTube',
          durationMs: video.duration?.inMilliseconds ?? 0,
          uri: '',
          dataPath: '',
          isLocal: false,
          youtubeVideoId: videoId,
          thumbnailUrl: thumb.isNotEmpty ? thumb : null,
        );
      }).toList();
    } on SocketException {
      throw Exception(
        'Sin conexión a internet. Verifica tu red e inténtalo de nuevo.',
      );
    } catch (e) {
      debugPrint('Spotix YouTube search error: $e');
      throw Exception('No se pudo completar la búsqueda en YouTube: $e');
    }
  }

  @override
  Future<String> getAudioStreamUrl(String videoId) async {
    final urls = await getAudioStreamUrls(videoId);
    return urls.first;
  }

  @override
  Future<List<String>> getAudioStreamUrls(String videoId) async {
    final cleanVideoId = videoId.trim();
    if (cleanVideoId.isEmpty) {
      throw Exception('ID de video de YouTube inválido o vacío.');
    }

    // 1. Primary on Android: native NewPipeExtractor via MethodChannel
    if (Platform.isAndroid) {
      final newPipeUrls = await _tryNewPipeExtractorUrls(cleanVideoId);
      if (newPipeUrls.isNotEmpty) {
        return newPipeUrls;
      }
    }

    // 2. Last fallback: youtube_explode_dart
    final explodeUrls = await _tryYoutubeExplodeUrls(cleanVideoId);
    if (explodeUrls.isNotEmpty) {
      return explodeUrls;
    }

    throw Exception('No se pudo reproducir esta versión, prueba otra.');
  }

  Future<List<String>> _tryNewPipeExtractorUrls(String videoId) async {
    try {
      final rawList = await _newpipeChannel.invokeMethod<List<dynamic>>(
        'getAudioStreamUrls',
        <String, dynamic>{'videoId': videoId},
      );
      if (rawList == null || rawList.isEmpty) {
        debugPrint(
          'Spotix NewPipeExtractor devolvió lista vacía (videoId=$videoId)',
        );
        return const [];
      }

      final validUrls = <String>[];
      for (final item in rawList) {
        final urlString = (item?.toString() ?? '').trim();
        final uri = Uri.tryParse(urlString);
        if (urlString.isNotEmpty &&
            uri != null &&
            uri.hasScheme &&
            uri.hasAuthority) {
          validUrls.add(urlString);
        }
      }

      if (validUrls.isNotEmpty) {
        debugPrint(
          'Spotix YouTube OK [NewPipeExtractor]: videoId=$videoId '
          '(${validUrls.length} URLs)',
        );
      }
      return validUrls;
    } on PlatformException catch (e) {
      debugPrint(
        'Spotix NewPipeExtractor ERROR [${e.code}] (videoId=$videoId): ${e.message}',
      );
    } catch (e) {
      debugPrint('Spotix NewPipeExtractor ERROR (videoId=$videoId): $e');
    }
    return const [];
  }

  Future<List<String>> _tryYoutubeExplodeUrls(String videoId) async {
    final clients = <({String name, YoutubeApiClient client})>[
      (name: 'ios', client: YoutubeApiClient.ios),
      (name: 'androidSdkless', client: YoutubeApiClient.androidSdkless),
    ];

    for (final entry in clients) {
      try {
        final manifest = await _yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: [entry.client],
          requireWatchPage: false,
        );

        final audioStreams = manifest.audioOnly.sortByBitrate();
        if (audioStreams.isEmpty) continue;

        final mp4Streams = audioStreams.where(
          (s) => s.codec.mimeType.toLowerCase().contains('audio/mp4'),
        );
        final ordered = [
          ...mp4Streams,
          ...audioStreams.where(
            (s) => !s.codec.mimeType.toLowerCase().contains('audio/mp4'),
          ),
        ];

        final validUrls = <String>[];
        for (final stream in ordered) {
          final uri = stream.url;
          final urlString = uri.toString().trim();
          if (urlString.isNotEmpty && uri.hasScheme && uri.hasAuthority) {
            validUrls.add(urlString);
          }
        }

        if (validUrls.isNotEmpty) {
          debugPrint(
            'Spotix YouTube OK [youtube_explode:${entry.name}]: '
            'videoId=$videoId (${validUrls.length} URLs)',
          );
          return validUrls;
        }
      } on SocketException {
        throw Exception('Sin conexión a internet para reproducir desde YouTube.');
      } catch (e) {
        debugPrint(
          'Spotix YouTube ERROR [youtube_explode:${entry.name}] '
          '(videoId=$videoId): type=${e.runtimeType} msg=$e',
        );
      }
    }
    return const [];
  }

  @override
  void dispose() {
    _yt.close();
  }
}
