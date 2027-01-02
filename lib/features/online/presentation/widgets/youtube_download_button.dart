import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../providers/online_provider.dart';

class YoutubeDownloadButton extends ConsumerWidget {
  const YoutubeDownloadButton({
    super.key,
    required this.song,
    this.iconColor = AppColors.textSecondary,
  });

  final SongEntity song;
  final Color iconColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final videoId = song.youtubeVideoId ?? '';
    final downloadState = ref.watch(
      youtubeDownloadProvider.select((map) => map[videoId]),
    );

    final status = downloadState?.status ?? YoutubeDownloadStatus.idle;

    if (status == YoutubeDownloadStatus.downloading) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              value: downloadState?.progress,
              strokeWidth: 2.2,
              color: primary,
              backgroundColor: Colors.white12,
            ),
          ),
        ),
      );
    }

    if (status == YoutubeDownloadStatus.completed) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: Icon(
            Icons.check_circle_rounded,
            color: primary,
            size: 22,
          ),
        ),
      );
    }

    return IconButton(
      icon: Icon(
        Icons.download_rounded,
        color: iconColor,
        size: 22,
      ),
      tooltip: 'Descargar al dispositivo',
      onPressed: () async {
        final result = await ref
            .read(youtubeDownloadProvider.notifier)
            .downloadSong(song);
        if (!context.mounted) return;

        if (result.status == YoutubeDownloadStatus.completed) {
          final location = result.savedLocation ?? 'Music/Spotix';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Descargada en $location')),
          );
        } else if (result.status == YoutubeDownloadStatus.failed) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.errorMessage ?? 'No se pudo descargar la canción.',
              ),
            ),
          );
        }
      },
    );
  }
}
