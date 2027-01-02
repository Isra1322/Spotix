import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/widgets/add_to_playlist_sheet.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../../songs/presentation/widgets/delete_song_dialog.dart';
import '../../../songs/presentation/widgets/edit_song_info_dialog.dart';
import '../providers/sleep_timer_provider.dart';
import 'share_song_sheet.dart';
import 'sleep_timer_sheet.dart';

Future<void> showSongOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  SongEntity song, {
  int? playlistId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceElevated,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => SongOptionsBottomSheet(
      parentContext: context,
      song: song,
      playlistId: playlistId,
    ),
  );
}

class SongOptionsBottomSheet extends ConsumerWidget {
  const SongOptionsBottomSheet({
    super.key,
    required this.parentContext,
    required this.song,
    this.playlistId,
  });

  final BuildContext parentContext;
  final SongEntity song;
  final int? playlistId;

  Future<void> _changeArtwork(BuildContext sheetContext, WidgetRef ref) async {
    final notifier = ref.read(customArtworksProvider.notifier);
    Navigator.of(sheetContext).pop();

    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 80,
      );
      if (picked == null) return;

      final savedPath = await notifier.setCustomArtwork(song.id, picked.path);
      if (parentContext.mounted && savedPath != null) {
        ScaffoldMessenger.of(parentContext).showSnackBar(
          const SnackBar(content: Text('Portada actualizada')),
        );
      }
    } catch (e) {
      if (parentContext.mounted) {
        ScaffoldMessenger.of(parentContext).showSnackBar(
          SnackBar(content: Text('No se pudo cambiar la portada: $e')),
        );
      }
    }
  }

  Future<void> _restoreArtwork(
    BuildContext sheetContext,
    WidgetRef ref,
  ) async {
    final notifier = ref.read(customArtworksProvider.notifier);
    Navigator.of(sheetContext).pop();

    await notifier.removeCustomArtwork(song.id);
    if (parentContext.mounted) {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        const SnackBar(content: Text('Portada original restaurada')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final favoriteIds = ref.watch(favoriteIdsProvider).value ?? const <int>{};
    final isFavorite = favoriteIds.contains(song.id);
    final hasCustomArtwork = ref.watch(
      customArtworksProvider.select(
        (v) => v.value?.containsKey(song.id) ?? false,
      ),
    );
    final timerState = ref.watch(sleepTimerProvider);

    final mediaQuery = MediaQuery.of(context);
    final bottomPadding =
        mediaQuery.viewInsets.bottom + mediaQuery.padding.bottom + 12;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: mediaQuery.size.height * 0.85,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.textMuted,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                SongArtwork(
                  songId: song.id,
                  imageUrl: song.thumbnailUrl,
                  size: 48,
                  borderRadius: 6,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.surfaceHighlight, height: 1),
          ListTile(
            leading: const Icon(
              Icons.share_outlined,
              color: AppColors.textPrimary,
            ),
            title: const Text(
              'Compartir',
              style: TextStyle(color: AppColors.textPrimary),
            ),
            onTap: () async {
              Navigator.of(context).pop();
              if (!song.isLocal && song.youtubeVideoId != null) {
                try {
                  await SharePlus.instance.share(
                    ShareParams(
                      text:
                          '${song.title} - ${song.artist}\nhttps://www.youtube.com/watch?v=${song.youtubeVideoId}',
                    ),
                  );
                } catch (_) {}
                return;
              }
              if (parentContext.mounted) {
                showShareSongSheet(parentContext, ref, song);
              }
            },
          ),
          ListTile(
            leading: Icon(
              timerState.isActive
                  ? Icons.bedtime_rounded
                  : Icons.bedtime_outlined,
              color: timerState.isActive
                  ? primary
                  : AppColors.textPrimary,
            ),
            title: Text(
              'Temporizador de apagado',
              style: TextStyle(
                color: timerState.isActive
                    ? primary
                    : AppColors.textPrimary,
              ),
            ),
            subtitle: timerState.isActive
                ? Text(
                    timerState.stopAtEndOfTrack
                        ? 'Al terminar la canción actual'
                        : 'Restante: ${timerState.formattedRemaining}',
                    style: TextStyle(
                      color: primary,
                      fontSize: 12,
                    ),
                  )
                : null,
            onTap: () {
              Navigator.of(context).pop();
              if (parentContext.mounted) {
                showSleepTimerSheet(parentContext);
              }
            },
          ),
          if (song.isLocal) ...[
            ListTile(
              leading: const Icon(
                Icons.add_circle_outline,
                color: AppColors.textPrimary,
              ),
              title: const Text(
                'Agregar a playlist',
                style: TextStyle(color: AppColors.textPrimary),
              ),
              onTap: () {
                Navigator.of(context).pop();
                if (parentContext.mounted) {
                  showAddToPlaylistSheet(parentContext, ref, song);
                }
              },
            ),
            if (playlistId != null)
              ListTile(
                leading: const Icon(
                  Icons.remove_circle_outline,
                  color: AppColors.textPrimary,
                ),
                title: const Text(
                  'Eliminar de esta playlist',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () async {
                  Navigator.of(context).pop();
                  await ref
                      .read(playlistsProvider.notifier)
                      .removeSongFromPlaylist(playlistId!, song.id);
                  if (parentContext.mounted) {
                    ScaffoldMessenger.of(parentContext).showSnackBar(
                      const SnackBar(
                        content: Text('Canción eliminada de la playlist'),
                      ),
                    );
                  }
                },
              )
            else if (isFavorite)
              ListTile(
                leading: const Icon(
                  Icons.remove_circle_outline,
                  color: AppColors.textPrimary,
                ),
                title: const Text(
                  'Quitar de tus me gusta',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () async {
                  Navigator.of(context).pop();
                  await ref
                      .read(favoriteIdsProvider.notifier)
                      .toggleFavorite(song.id);
                  if (parentContext.mounted) {
                    ScaffoldMessenger.of(parentContext).showSnackBar(
                      const SnackBar(
                        content: Text('Quitada de tus me gusta'),
                      ),
                    );
                  }
                },
              ),
            ListTile(
              leading: const Icon(
                Icons.edit_outlined,
                color: AppColors.textPrimary,
              ),
              title: const Text(
                'Editar información',
                style: TextStyle(color: AppColors.textPrimary),
              ),
              onTap: () {
                Navigator.of(context).pop();
                if (parentContext.mounted) {
                  showEditSongInfoDialog(parentContext, ref, song);
                }
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.image_outlined,
                color: AppColors.textPrimary,
              ),
              title: const Text(
                'Cambiar portada',
                style: TextStyle(color: AppColors.textPrimary),
              ),
              onTap: () => _changeArtwork(context, ref),
            ),
            if (hasCustomArtwork)
              ListTile(
                leading: const Icon(
                  Icons.restore,
                  color: AppColors.textPrimary,
                ),
                title: const Text(
                  'Restaurar portada original',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () => _restoreArtwork(context, ref),
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: AppColors.error,
              ),
              title: const Text(
                'Eliminar del dispositivo',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () {
                Navigator.of(context).pop();
                if (parentContext.mounted) {
                  confirmAndDeleteSong(parentContext, ref, song);
                }
              },
            ),
          ],
          const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
