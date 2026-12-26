import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../features/library/presentation/providers/library_provider.dart';
import '../theme/app_theme.dart';

class _ArtworkMemoryCache {
  _ArtworkMemoryCache._();

  static const int _maxEntries = 300;
  static final OnAudioQuery _audioQuery = OnAudioQuery();
  static final LinkedHashMap<String, Uint8List?> _cache =
      LinkedHashMap<String, Uint8List?>();
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  static String _key(int songId, int quality, String? customPath) =>
      '${songId}_${quality}_${customPath ?? ''}';

  static void invalidate(int songId) {
    final prefix = '${songId}_';
    _cache.removeWhere((key, _) => key.startsWith(prefix));
  }

  static bool contains(int songId, int quality, String? customPath) =>
      _cache.containsKey(_key(songId, quality, customPath));

  static Uint8List? get(int songId, int quality, String? customPath) {
    final key = _key(songId, quality, customPath);
    if (!_cache.containsKey(key)) return null;
    final value = _cache.remove(key);
    _cache[key] = value;
    return value;
  }

  static Future<Uint8List?> fetch(
    int songId,
    int quality,
    String? customPath,
  ) {
    final key = _key(songId, quality, customPath);
    if (_cache.containsKey(key)) {
      return Future<Uint8List?>.value(get(songId, quality, customPath));
    }

    return _inFlight.putIfAbsent(key, () async {
      try {
        Uint8List? bytes;
        if (customPath != null && customPath.isNotEmpty) {
          final file = File(customPath);
          if (file.existsSync()) {
            bytes = await file.readAsBytes();
          }
        }
        bytes ??= await _audioQuery.queryArtwork(
          songId,
          ArtworkType.AUDIO,
          format: ArtworkFormat.JPEG,
          size: quality,
        );
        final normalized = (bytes != null && bytes.isNotEmpty) ? bytes : null;
        _put(key, normalized);
        return normalized;
      } catch (_) {
        _put(key, null);
        return null;
      } finally {
        _inFlight.remove(key);
      }
    });
  }

  static void _put(String key, Uint8List? value) {
    if (_cache.length >= _maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = value;
  }
}

/// Displays local audio artwork (preferring custom artwork if configured)
/// with an in-memory cache and Spotify-style fallback.
class SongArtwork extends ConsumerStatefulWidget {
  const SongArtwork({
    super.key,
    required this.songId,
    this.imageUrl,
    this.size = 48,
    this.borderRadius = 4,
    this.isCircular = false,
    this.artworkQuality = 200,
  });

  final int songId;
  final String? imageUrl;
  final double size;
  final double borderRadius;
  final bool isCircular;
  final int artworkQuality;

  static void invalidateCache(int songId) {
    _ArtworkMemoryCache.invalidate(songId);
  }

  @override
  ConsumerState<SongArtwork> createState() => _SongArtworkState();
}

class _SongArtworkState extends ConsumerState<SongArtwork>
    with AutomaticKeepAliveClientMixin {
  Uint8List? _bytes;
  String? _loadedCustomPath;
  int? _loadedSongId;
  int? _loadedQuality;

  @override
  bool get wantKeepAlive => true;

  void _ensureLoaded(String? customPath) {
    final alreadySynced = _loadedSongId == widget.songId &&
        _loadedQuality == widget.artworkQuality &&
        _loadedCustomPath == customPath &&
        _ArtworkMemoryCache.contains(
          widget.songId,
          widget.artworkQuality,
          customPath,
        );

    if (alreadySynced) return;

    _loadedSongId = widget.songId;
    _loadedQuality = widget.artworkQuality;
    _loadedCustomPath = customPath;

    if (_ArtworkMemoryCache.contains(
      widget.songId,
      widget.artworkQuality,
      customPath,
    )) {
      _bytes = _ArtworkMemoryCache.get(
        widget.songId,
        widget.artworkQuality,
        customPath,
      );
      return;
    }

    _bytes = null;
    final requestedId = widget.songId;
    final requestedQuality = widget.artworkQuality;
    final requestedPath = customPath;

    _ArtworkMemoryCache.fetch(requestedId, requestedQuality, requestedPath)
        .then((bytes) {
      if (!mounted) return;
      if (widget.songId != requestedId ||
          widget.artworkQuality != requestedQuality ||
          _loadedCustomPath != requestedPath) {
        return;
      }
      setState(() {
        _bytes = bytes;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (widget.size * dpr).round().clamp(48, 800);

    final Widget content;
    final remoteUrl = widget.imageUrl;
    if (remoteUrl != null && remoteUrl.isNotEmpty) {
      content = Image.network(
        remoteUrl,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
        errorBuilder: (_, _, _) => _ArtworkFallback(size: widget.size),
      );
    } else {
      final customPath = ref.watch(
        customArtworksProvider.select((v) => v.value?[widget.songId]),
      );
      _ensureLoaded(customPath);

      if (_bytes != null) {
        content = Image.memory(
          _bytes!,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          cacheWidth: cachePx,
          cacheHeight: cachePx,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _ArtworkFallback(size: widget.size),
        );
      } else {
        content = _ArtworkFallback(size: widget.size);
      }
    }

    final child = SizedBox(
      width: widget.size,
      height: widget.size,
      child: content,
    );

    if (widget.isCircular || widget.borderRadius >= widget.size / 2) {
      return ClipOval(child: child);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: child,
    );
  }
}

class _ArtworkFallback extends StatelessWidget {
  const _ArtworkFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.surfaceHighlight,
            AppColors.surfaceElevated,
          ],
        ),
      ),
      child: Icon(
        Icons.music_note_rounded,
        color: AppColors.textSecondary,
        size: size * 0.45,
      ),
    );
  }
}
