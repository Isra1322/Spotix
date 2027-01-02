import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/song_artwork.dart';
import '../../../songs/domain/entities/song_entity.dart';
import '../../../songs/presentation/providers/songs_provider.dart';

Future<void> showShareSongSheet(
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
    builder: (_) => ShareSongSheet(
      parentContext: context,
      song: song,
    ),
  );
}

class ShareSongSheet extends ConsumerWidget {
  const ShareSongSheet({
    super.key,
    required this.parentContext,
    required this.song,
  });

  final BuildContext parentContext;
  final SongEntity song;

  bool _validateFileExists(BuildContext sheetContext) {
    if (song.dataPath.isNotEmpty && File(song.dataPath).existsSync()) {
      return true;
    }
    if (parentContext.mounted) {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        const SnackBar(
          content: Text('No se encontró el archivo de audio en el dispositivo'),
        ),
      );
    }
    return false;
  }

  Future<void> _openSystemShare(BuildContext sheetContext) async {
    Navigator.of(sheetContext).pop();
    if (!_validateFileExists(sheetContext)) return;

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(song.dataPath)],
          text: '${song.title} - ${song.artist}',
        ),
      );
    } catch (e) {
      if (parentContext.mounted) {
        ScaffoldMessenger.of(parentContext).showSnackBar(
          SnackBar(content: Text('No se pudo compartir la canción: $e')),
        );
      }
    }
  }

  Future<void> _shareToPackage(
    BuildContext sheetContext,
    WidgetRef ref,
    String packageName,
  ) async {
    Navigator.of(sheetContext).pop();
    if (!_validateFileExists(sheetContext)) return;

    try {
      final launched = await ref
          .read(songsRepositoryProvider)
          .shareSongToApp(song, packageName);
      if (launched) return;

      // App not installed or unavailable: fallback to full Android share sheet
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(song.dataPath)],
          text: '${song.title} - ${song.artist}',
        ),
      );
    } catch (e) {
      if (parentContext.mounted) {
        ScaffoldMessenger.of(parentContext).showSnackBar(
          SnackBar(content: Text('No se pudo compartir la canción: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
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
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Compartir',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  SongArtwork(songId: song.id, size: 48, borderRadius: 6),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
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
          ),
          const Divider(color: AppColors.surfaceHighlight, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ShareTargetButton(
                  label: 'WhatsApp',
                  icon: Icons.chat_rounded,
                  backgroundColor: const Color(0xFF1A3A28),
                  iconColor: const Color(0xFF25D366),
                  borderColor: const Color(0xFF25D366).withValues(alpha: 0.35),
                  onTap: () => _shareToPackage(context, ref, 'com.whatsapp'),
                ),
                _ShareTargetButton(
                  label: 'Telegram',
                  icon: Icons.send_rounded,
                  backgroundColor: const Color(0xFF172E3D),
                  iconColor: const Color(0xFF2AABEE),
                  borderColor: const Color(0xFF2AABEE).withValues(alpha: 0.35),
                  onTap: () =>
                      _shareToPackage(context, ref, 'org.telegram.messenger'),
                ),
                _ShareTargetButton(
                  label: 'Quick Share',
                  icon: Icons.share_rounded,
                  backgroundColor: primary.withValues(alpha: 0.14),
                  iconColor: primary,
                  borderColor: primary.withValues(alpha: 0.35),
                  onTap: () => _openSystemShare(context),
                ),
                _ShareTargetButton(
                  label: 'Más',
                  icon: Icons.more_horiz_rounded,
                  backgroundColor: AppColors.surfaceElevated,
                  iconColor: AppColors.textPrimary,
                  borderColor: AppColors.surfaceHighlight,
                  onTap: () => _openSystemShare(context),
                ),
              ],
            ),
          ),
        ],
          ),
        ),
      ),
    );
  }
}

class _ShareTargetButton extends StatelessWidget {
  const _ShareTargetButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: backgroundColor,
            shape: CircleBorder(
              side: BorderSide(color: borderColor, width: 1.2),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(icon, color: iconColor, size: 26),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
