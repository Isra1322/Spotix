import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/repositories/songs_repository.dart';

class PermissionDeniedPage extends StatelessWidget {
  const PermissionDeniedPage({
    super.key,
    required this.status,
    required this.onRetry,
  });

  final AudioPermissionStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isPermanent = status == AudioPermissionStatus.permanentlyDenied;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.library_music_rounded,
                    size: 48,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Permiso de audio necesario',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isPermanent
                      ? 'Blue Up necesita acceso a tus archivos de audio locales para reproducir tu música. Activa el permiso en la configuración de la aplicación.'
                      : 'Para encontrar y reproducir las canciones guardadas en tu dispositivo, concede acceso a tu biblioteca de audio.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  onPressed: isPermanent ? openAppSettings : onRetry,
                  child: Text(
                    isPermanent ? 'Abrir configuración' : 'Conceder permiso',
                  ),
                ),
                if (isPermanent) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: onRetry,
                    child: Text(
                      'Ya lo activé, reintentar',
                      style: TextStyle(color: primary),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
