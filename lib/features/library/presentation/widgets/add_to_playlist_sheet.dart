import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../providers/library_provider.dart';

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  SongEntity song,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceElevated,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _AddToPlaylistSheet(
      parentContext: context,
      song: song,
    ),
  );
}

class _AddToPlaylistSheet extends ConsumerWidget {
  const _AddToPlaylistSheet({
    required this.parentContext,
    required this.song,
  });

  final BuildContext parentContext;
  final SongEntity song;

  Future<void> _createNewPlaylistAndAdd(
    BuildContext sheetContext,
    WidgetRef ref,
  ) async {
    // Capture notifier before popping so we never read from a disposed WidgetRef.
    final notifier = ref.read(playlistsProvider.notifier);
    Navigator.of(sheetContext).pop();

    if (!parentContext.mounted) return;
    final name = await showPlaylistNameDialog(
      parentContext,
      title: 'Crear playlist',
      confirmLabel: 'Crear',
    );
    if (name == null || name.trim().isEmpty) return;

    final created = await notifier.createPlaylist(name);
    await notifier.addSongToPlaylist(created.id, song.id);

    if (parentContext.mounted) {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        SnackBar(
          content: Text(
            'Playlist "${created.name}" creada y canción añadida',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final playlistsAsync = ref.watch(playlistsProvider);
    final mediaQuery = MediaQuery.of(context);
    final bottomPadding =
        mediaQuery.viewInsets.bottom + mediaQuery.padding.bottom + 12;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: mediaQuery.size.height * 0.85,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, 16, 0, bottomPadding),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Añadir "${song.title}" a playlist',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.add_rounded, color: primary),
              ),
              title: const Text(
                'Nueva playlist',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () => _createNewPlaylistAndAdd(context, ref),
            ),
            const Divider(color: AppColors.surfaceHighlight, height: 1),
            Flexible(
              child: playlistsAsync.when(
                data: (playlists) {
                  if (playlists.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Aún no tienes playlists. Crea una arriba.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlists.length,
                    itemBuilder: (context, index) {
                      final playlist = playlists[index];
                      return _PlaylistOptionTile(
                        playlistId: playlist.id,
                        playlistName: playlist.name,
                        songCount: playlist.songCount,
                        song: song,
                        parentContext: parentContext,
                      );
                    },
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Error al cargar playlists: $e'),
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _PlaylistOptionTile extends ConsumerWidget {
  const _PlaylistOptionTile({
    required this.playlistId,
    required this.playlistName,
    required this.songCount,
    required this.song,
    required this.parentContext,
  });

  final int playlistId;
  final String playlistName;
  final int songCount;
  final SongEntity song;
  final BuildContext parentContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final songIds =
        ref.watch(playlistSongIdsProvider(playlistId)).value ?? const <int>[];
    final isInPlaylist = songIds.contains(song.id);

    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surfaceHighlight,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(
          Icons.queue_music_rounded,
          color: AppColors.textSecondary,
        ),
      ),
      title: Text(
        playlistName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '$songCount canciones',
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
        ),
      ),
      trailing: Icon(
        isInPlaylist
            ? Icons.check_circle_rounded
            : Icons.add_circle_outline_rounded,
        color: isInPlaylist ? primary : AppColors.textSecondary,
      ),
      onTap: () async {
        final notifier = ref.read(playlistsProvider.notifier);
        Navigator.of(context).pop();
        if (isInPlaylist) {
          await notifier.removeSongFromPlaylist(playlistId, song.id);
          if (parentContext.mounted) {
            ScaffoldMessenger.of(parentContext).showSnackBar(
              SnackBar(content: Text('Eliminada de "$playlistName"')),
            );
          }
        } else {
          await notifier.addSongToPlaylist(playlistId, song.id);
          if (parentContext.mounted) {
            ScaffoldMessenger.of(parentContext).showSnackBar(
              SnackBar(content: Text('Añadida a "$playlistName"')),
            );
          }
        }
      },
    );
  }
}

Future<String?> showPlaylistNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialValue = '',
}) {
  final controller = TextEditingController(text: initialValue);
  String? errorText;

  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          void submit() {
            final text = controller.text.trim();
            if (text.isEmpty) {
              setState(() => errorText = 'Ingresa un nombre');
              return;
            }
            Navigator.of(dialogContext).pop(text);
          }

          return AlertDialog(
            scrollable: true,
            title: Text(title),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Nombre de la playlist',
                errorText: errorText,
              ),
              onChanged: (_) {
                if (errorText != null) {
                  setState(() => errorText = null);
                }
              },
              onSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: submit,
                child: Text(confirmLabel),
              ),
            ],
          );
        },
      );
    },
  );
}
