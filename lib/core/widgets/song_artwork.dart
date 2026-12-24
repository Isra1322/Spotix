import 'package:material_ui/material_ui.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../theme/app_theme.dart';

/// Displays local audio artwork with a consistent Spotify-style fallback.
class SongArtwork extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: QueryArtworkWidget(
          id: songId,
          type: ArtworkType.AUDIO,
          artworkWidth: size,
          artworkHeight: size,
          artworkFit: BoxFit.cover,
          size: artworkQuality,
          keepOldArtwork: true,
          nullArtworkWidget: _ArtworkFallback(size: size),
        ),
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
