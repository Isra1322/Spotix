import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/profile_provider.dart';

class ProfileSettingsPage extends ConsumerStatefulWidget {
  const ProfileSettingsPage({super.key});

  @override
  ConsumerState<ProfileSettingsPage> createState() =>
      _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends ConsumerState<ProfileSettingsPage> {
  final _nameController = TextEditingController();
  final _imagePicker = ImagePicker();
  bool _initializedName = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 800,
    );
    if (picked == null) return;

    setState(() => _isSaving = true);
    try {
      await ref
          .read(profileControllerProvider.notifier)
          .updateAvatar(picked.path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto de perfil actualizada')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(profileControllerProvider.notifier).removeAvatar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto de perfil eliminada')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    try {
      await ref
          .read(profileControllerProvider.notifier)
          .saveName(_nameController.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nombre guardado')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileControllerProvider);
    final profile = profileAsync.value;

    if (profile != null && !_initializedName) {
      _nameController.text = profile.name;
      _initializedName = true;
    }

    final avatarPath = profile?.avatarPath;
    final hasAvatar =
        avatarPath != null && File(avatarPath).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 56,
                  backgroundColor: AppColors.surfaceElevated,
                  backgroundImage:
                      hasAvatar ? FileImage(File(avatarPath)) : null,
                  child: !hasAvatar
                      ? const Icon(
                          Icons.person_rounded,
                          size: 56,
                          color: AppColors.textSecondary,
                        )
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: AppColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _isSaving ? null : _pickAvatar,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.camera_alt_rounded,
                          size: 20,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _isSaving ? null : _pickAvatar,
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: Text(hasAvatar ? 'Cambiar foto' : 'Elegir foto'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                ),
              ),
              if (hasAvatar) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _isSaving ? null : _removeAvatar,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Quitar foto'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Tu nombre',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _saveName(),
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Ej. Israel',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _saveName,
              child: const Text('Guardar nombre'),
            ),
          ),
          const SizedBox(height: 28),
          const Divider(color: AppColors.surfaceHighlight),
          const SizedBox(height: 12),
          const Text(
            'Biblioteca local',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SwitchListTile(
              value: profile?.hideShortAndWhatsappAudio ?? false,
              activeThumbColor: AppColors.primary,
              title: const Text(
                'Ocultar audios cortos o de WhatsApp',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                  fontSize: 15,
                ),
              ),
              subtitle: const Text(
                'Excluye pistas menores a 30s o archivos con nombre "AUD-..." de la lista principal.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              onChanged: (value) {
                ref
                    .read(profileControllerProvider.notifier)
                    .setHideShortAndWhatsappAudio(value);
              },
            ),
          ),
        ],
      ),
    );
  }
}
