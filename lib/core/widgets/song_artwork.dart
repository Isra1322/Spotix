import 'dart:collection';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../theme/app_theme.dart';

class _ArtworkMemoryCache {
  _ArtworkMemoryCache._();

  static const int _maxEntries = 300;
  static final OnAudioQuery _audioQuery = OnAudioQuery();
  static final LinkedHashMap<String, Uint8List?> _cache =
      LinkedHashMap<String, Uint8List?>();
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  static String _key(int songId, int quality) => '${songId}_$quality';

  static bool contains(int songId, int quality) =>
      _cache.containsKey(_key(songId, quality));

  static Uint8List? get(int songId, int quality) {
    final key = _key(songId, quality);
    if (!_cache.containsKey(key)) return null;
    final value = _cache.remove(key);
    _cache[key] = value;
    return value;
  }

  static Future<Uint8List?> fetch(int songId, int quality) {
    final key = _key(songId, quality);
    if (_cache.containsKey(key)) {
      return Future<Uint8List?>.value(get(songId, quality));
    }

    return _inFlight.putIfAbsent(key, () async {
      try {
        final bytes = await _audioQuery.queryArtwork(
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

/// Displays local audio artwork with an in-memory cache and Spotify-style fallback.
class SongArtwork extends StatefulWidget {
  const SongArtwork({
    super.key,
    required this.songId,
    this.size = 48,
    this.borderRadius = 4,
    this.artworkQuality = 200,
  });

  final int songId;
  final double size;
  final double borderRadius;
  final int artworkQuality;

  @override
  State<SongArtwork> createState() => _SongArtworkState();
}

class _SongArtworkState extends State<SongArtwork>
    with AutomaticKeepAliveClientMixin {
  Uint8List? _bytes;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadArtwork();
  }

  @override
  void didUpdateWidget(covariant SongArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songId != widget.songId ||
        oldWidget.artworkQuality != widget.artworkQuality) {
      _loadArtwork();
    }
  }

  void _loadArtwork() {
    if (_ArtworkMemoryCache.contains(widget.songId, widget.artworkQuality)) {
      _bytes = _ArtworkMemoryCache.get(widget.songId, widget.artworkQuality);
      return;
    }

    _bytes = null;
    final requestedId = widget.songId;
    final requestedQuality = widget.artworkQuality;

    _ArtworkMemoryCache.fetch(requestedId, requestedQuality).then((bytes) {
      if (!mounted) return;
      if (widget.songId != requestedId ||
          widget.artworkQuality != requestedQuality) {
        return;
      }
      if (bytes != null) {
        setState(() {
          _bytes = bytes;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (widget.size * dpr).round().clamp(48, 800);

    final Widget content;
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

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: content,
      ),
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
