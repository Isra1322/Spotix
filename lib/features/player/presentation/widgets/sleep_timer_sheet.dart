import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/sleep_timer_provider.dart';

Future<void> showSleepTimerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF1E1E1E),
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => SleepTimerSheet(parentContext: context),
  );
}

class SleepTimerSheet extends ConsumerWidget {
  const SleepTimerSheet({
    super.key,
    required this.parentContext,
  });

  final BuildContext parentContext;

  static const _presets = <({String label, Duration duration})>[
    (label: '5 minutos', duration: Duration(minutes: 5)),
    (label: '10 minutos', duration: Duration(minutes: 10)),
    (label: '15 minutos', duration: Duration(minutes: 15)),
    (label: '30 minutos', duration: Duration(minutes: 30)),
    (label: '45 minutos', duration: Duration(minutes: 45)),
    (label: '1 hora', duration: Duration(hours: 1)),
  ];

  void _selectDuration(
    BuildContext sheetContext,
    WidgetRef ref,
    String label,
    Duration duration,
  ) {
    final messenger = ScaffoldMessenger.maybeOf(parentContext);
    ref.read(sleepTimerProvider.notifier).startTimer(duration);
    Navigator.of(sheetContext).pop();
    messenger?.showSnackBar(
      SnackBar(content: Text('La música se pausará en $label')),
    );
  }

  void _selectEndOfTrack(BuildContext sheetContext, WidgetRef ref) {
    final messenger = ScaffoldMessenger.maybeOf(parentContext);
    ref.read(sleepTimerProvider.notifier).setStopAtEndOfTrack();
    Navigator.of(sheetContext).pop();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('La música se pausará al terminar esta canción'),
      ),
    );
  }

  void _cancelTimer(BuildContext sheetContext, WidgetRef ref) {
    final messenger = ScaffoldMessenger.maybeOf(parentContext);
    ref.read(sleepTimerProvider.notifier).cancel();
    Navigator.of(sheetContext).pop();
    messenger?.showSnackBar(
      const SnackBar(content: Text('Temporizador cancelado')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                  Icon(
                    Icons.bedtime_outlined,
                    color: timerState.isActive
                        ? AppColors.primary
                        : AppColors.textPrimary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Temporizador de apagado',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (timerState.isActive) ...[
                          const SizedBox(height: 2),
                          Text(
                            timerState.stopAtEndOfTrack
                                ? 'Se pausará al terminar la canción actual'
                                : 'Tiempo restante: ${timerState.formattedRemaining}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: AppColors.surfaceHighlight, height: 1),
            for (final preset in _presets)
              ListTile(
                title: Text(
                  preset.label,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () => _selectDuration(
                  context,
                  ref,
                  preset.label,
                  preset.duration,
                ),
              ),
            ListTile(
              leading: Icon(
                Icons.music_note_outlined,
                color: timerState.stopAtEndOfTrack
                    ? AppColors.primary
                    : AppColors.textSecondary,
              ),
              title: Text(
                'Al terminar la canción actual',
                style: TextStyle(
                  color: timerState.stopAtEndOfTrack
                      ? AppColors.primary
                      : AppColors.textPrimary,
                  fontWeight: timerState.stopAtEndOfTrack
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
              trailing: timerState.stopAtEndOfTrack
                  ? const Icon(
                      Icons.check_rounded,
                      color: AppColors.primary,
                    )
                  : null,
              onTap: () => _selectEndOfTrack(context, ref),
            ),
            if (timerState.isActive) ...[
              const Divider(color: AppColors.surfaceHighlight, height: 1),
              ListTile(
                leading: const Icon(
                  Icons.timer_off_outlined,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Cancelar temporizador',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => _cancelTimer(context, ref),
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
