import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/equalizer_state.dart';
import '../providers/equalizer_provider.dart';

class EqualizerPage extends ConsumerWidget {
  const EqualizerPage({super.key});

  String _formatFreq(int hz) {
    if (hz >= 1000) {
      final khz = hz / 1000.0;
      final formatted = khz == khz.roundToDouble()
          ? khz.toInt().toString()
          : khz.toStringAsFixed(1);
      return '$formatted kHz';
    }
    return '$hz Hz';
  }

  String _formatDb(int levelMb) {
    final db = (levelMb / 100.0).round();
    if (db > 0) return '+$db dB';
    return '$db dB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eqState = ref.watch(equalizerControllerProvider);
    final notifier = ref.read(equalizerControllerProvider.notifier);

    final minDb = (eqState.minLevelMb / 100.0).round();
    final maxDb = (eqState.maxLevelMb / 100.0).round();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Ecualizador'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Switch(
              value: eqState.isEnabled,
              activeThumbColor: Colors.black,
              activeTrackColor: AppColors.primary,
              inactiveThumbColor: AppColors.textSecondary,
              inactiveTrackColor: AppColors.surfaceElevated,
              onChanged: notifier.toggleEnabled,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Info banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: eqState.isEnabled
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : AppColors.surfaceHighlight,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: eqState.isEnabled
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Tu configuración se guardará y se aplicará automáticamente al reproducir una canción.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Presets section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Presets',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: eqState.isEnabled ? notifier.reset : null,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Restablecer'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  disabledForegroundColor: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: EqualizerPreset.defaults.map((preset) {
              final isSelected = eqState.selectedPreset == preset.name;
              return ChoiceChip(
                label: Text(preset.name),
                selected: isSelected,
                showCheckmark: false,
                onSelected: eqState.isEnabled
                    ? (_) => notifier.selectPreset(preset)
                    : null,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surfaceElevated,
                disabledColor: AppColors.surface,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.surfaceHighlight,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                labelStyle: TextStyle(
                  color: !eqState.isEnabled
                      ? AppColors.textMuted
                      : (isSelected ? Colors.black : AppColors.textPrimary),
                  fontWeight:
                      isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 13,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),

          // Frequency bands card
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceElevated),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Bandas de frecuencia',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '$minDb a +$maxDb dB',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 230,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(eqState.bandLevelsMb.length, (i) {
                      final levelMb = eqState.bandLevelsMb[i];
                      final freqHz = i < eqState.centerFreqsHz.length
                          ? eqState.centerFreqsHz[i]
                          : 1000;

                      return Expanded(
                        child: Column(
                          children: [
                            Text(
                              _formatDb(levelMb),
                              style: TextStyle(
                                color: eqState.isEnabled
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: RotatedBox(
                                quarterTurns: 3,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: eqState.isEnabled
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                    inactiveTrackColor:
                                        AppColors.surfaceHighlight,
                                    thumbColor: eqState.isEnabled
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                    overlayColor: AppColors.primary
                                        .withValues(alpha: 0.18),
                                    trackHeight: 4,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7,
                                    ),
                                  ),
                                  child: Slider(
                                    value: levelMb.toDouble().clamp(
                                          eqState.minLevelMb.toDouble(),
                                          eqState.maxLevelMb.toDouble(),
                                        ),
                                    min: eqState.minLevelMb.toDouble(),
                                    max: eqState.maxLevelMb.toDouble(),
                                    onChanged: eqState.isEnabled
                                        ? (val) => notifier.setBandLevel(
                                              i,
                                              val.round(),
                                            )
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _formatFreq(freqHz),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Bass Boost card
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceElevated),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Refuerzo de bajos',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${eqState.bassBoostPercent}%',
                      style: TextStyle(
                        color: eqState.isEnabled
                            ? AppColors.primary
                            : AppColors.textMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: eqState.isEnabled
                        ? AppColors.primary
                        : AppColors.textMuted,
                    inactiveTrackColor: AppColors.surfaceHighlight,
                    thumbColor: eqState.isEnabled
                        ? AppColors.primary
                        : AppColors.textMuted,
                    overlayColor: AppColors.primary.withValues(alpha: 0.18),
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 7,
                    ),
                  ),
                  child: Slider(
                    value: eqState.bassBoostPercent.toDouble(),
                    min: 0,
                    max: 100,
                    onChanged: eqState.isEnabled && eqState.bassBoostSupported
                        ? (val) => notifier.setBassBoostPercent(val.round())
                        : null,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '0%',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        '100%',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
