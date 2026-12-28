import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../domain/entities/song_entity.dart';

Future<void> showEditSongInfoDialog(
  BuildContext context,
  WidgetRef ref,
  SongEntity song,
) async {
  // Capture container & messenger from the mounted parent context before
  // any modal/dialog transitions occur.
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.maybeOf(context);

  final result = await showDialog<({String title, String artist})>(
    context: context,
    builder: (_) => _EditSongInfoDialog(song: song),
  );

  if (result == null) return;

  await container
      .read(customSongMetadataProvider.notifier)
      .setMetadata(song.id, result.title, result.artist);

  messenger?.showSnackBar(
    const SnackBar(content: Text('Información actualizada')),
  );
}

class _EditSongInfoDialog extends StatefulWidget {
  const _EditSongInfoDialog({required this.song});

  final SongEntity song;

  @override
  State<_EditSongInfoDialog> createState() => _EditSongInfoDialogState();
}

class _EditSongInfoDialogState extends State<_EditSongInfoDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.song.title);
    _artistController = TextEditingController(text: widget.song.artist);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final artist = _artistController.text.trim();
    if (title.isEmpty || artist.isEmpty) {
      setState(() {
        _errorText = 'Título y artista son obligatorios';
      });
      return;
    }
    Navigator.of(context).pop((title: title, artist: artist));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Editar información'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Título',
              hintText: 'Nombre de la canción',
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _artistController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Artista',
              hintText: 'Nombre del artista',
              errorText: _errorText,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
