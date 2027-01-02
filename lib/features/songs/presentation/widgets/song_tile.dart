import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../domain/entities/song_entity.dart';

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.isPlaying = false,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onAddToPlaylist,
    this.onRemoveFromPlaylist,
    this.onEditInfo,
    this.onChangeArtwork,
    this.onDeleteFromDevice,
    this.trailingAction,
    this.subtitleSuffix,
  });

  final SongEntity song;
  final VoidCallback onTap;
  final bool isPlaying;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onRemoveFromPlaylist;
  final VoidCallback? onEditInfo;
  final VoidCallback? onChangeArtwork;
  final VoidCallback? onDeleteFromDevice;
  final Widget? trailingAction;
  final String? subtitleSuffix;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final subtitleText = subtitleSuffix != null
        ? '${song.artist} • $subtitleSuffix'
        : '${song.artist} • ${DurationFormatter.formatMilliseconds(song.durationMs)}';

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: SongArtwork(
        songId: song.id,
        imageUrl: song.thumbnailUrl,
        size: 48,
        isCircular: true,
      ),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isPlaying ? primary : AppColors.textPrimary,
          fontWeight: isPlaying ? FontWeight.w600 : FontWeight.w500,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitleText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?trailingAction,
          if (onToggleFavorite != null)
            IconButton(
              icon: Icon(
                isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFavorite ? primary : AppColors.textSecondary,
                size: 20,
              ),
              onPressed: onToggleFavorite,
              tooltip: isFavorite ? 'Quitar de favoritos' : 'Añadir a favoritos',
            ),
          if (onAddToPlaylist != null ||
              onRemoveFromPlaylist != null ||
              onEditInfo != null ||
              onChangeArtwork != null ||
              onDeleteFromDevice != null)
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              color: AppColors.surfaceElevated,
              onSelected: (value) {
                if (value == 'add_playlist') onAddToPlaylist?.call();
                if (value == 'remove_playlist') onRemoveFromPlaylist?.call();
                if (value == 'edit_info') onEditInfo?.call();
                if (value == 'change_artwork') onChangeArtwork?.call();
                if (value == 'delete_device') onDeleteFromDevice?.call();
              },
              itemBuilder: (context) => [
                if (onAddToPlaylist != null)
                  const PopupMenuItem(
                    value: 'add_playlist',
                    child: Row(
                      children: [
                        Icon(Icons.playlist_add_rounded, size: 20),
                        SizedBox(width: 12),
                        Text('Añadir a playlist'),
                      ],
                    ),
                  ),
                if (onRemoveFromPlaylist != null)
                  const PopupMenuItem(
                    value: 'remove_playlist',
                    child: Row(
                      children: [
                        Icon(Icons.remove_circle_outline_rounded, size: 20),
                        SizedBox(width: 12),
                        Text('Quitar de la playlist'),
                      ],
                    ),
                  ),
                if (onEditInfo != null)
                  const PopupMenuItem(
                    value: 'edit_info',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 20),
                        SizedBox(width: 12),
                        Text('Editar información'),
                      ],
                    ),
                  ),
                if (onChangeArtwork != null)
                  const PopupMenuItem(
                    value: 'change_artwork',
                    child: Row(
                      children: [
                        Icon(Icons.image_outlined, size: 20),
                        SizedBox(width: 12),
                        Text('Cambiar portada'),
                      ],
                    ),
                  ),
                if (onDeleteFromDevice != null)
                  const PopupMenuItem(
                    value: 'delete_device',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: AppColors.error,
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Eliminar del dispositivo',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
