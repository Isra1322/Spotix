import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../player/presentation/providers/player_provider.dart';
import '../../data/datasources/equalizer_local_datasource.dart';
import '../../data/repositories/equalizer_repository_impl.dart';
import '../../domain/entities/equalizer_state.dart';
import '../../domain/repositories/equalizer_repository.dart';

final equalizerLocalDataSourceProvider =
    Provider<EqualizerLocalDataSource>((ref) {
  return EqualizerLocalDataSourceImpl();
});

final equalizerRepositoryProvider = Provider<EqualizerRepository>((ref) {
  return EqualizerRepositoryImpl(ref.watch(equalizerLocalDataSourceProvider));
});

class EqualizerNotifier extends Notifier<EqualizerState> {
  StreamSubscription<int?>? _sessionSubscription;
  bool _isInitialized = false;

  @override
  EqualizerState build() {
    final handler = ref.watch(audioHandlerProvider);

    _sessionSubscription?.cancel();
    _sessionSubscription = handler.androidAudioSessionIdStream.listen(
      (sessionId) {
        if (sessionId != null && sessionId > 0) {
          _attachAndApply(sessionId);
        }
      },
    );

    ref.onDispose(() {
      _sessionSubscription?.cancel();
      _sessionSubscription = null;
    });

    if (!_isInitialized) {
      _isInitialized = true;
      Future.microtask(() => _initialize(handler.androidAudioSessionId));
    }

    return const EqualizerState();
  }

  Future<void> _initialize(int? initialSessionId) async {
    final repo = ref.read(equalizerRepositoryProvider);
    final saved = await repo.loadSavedState();
    state = saved;

    if (initialSessionId != null && initialSessionId > 0) {
      await _attachAndApply(initialSessionId);
    }
  }

  Future<void> _attachAndApply(int sessionId) async {
    final repo = ref.read(equalizerRepositoryProvider);
    final attached = await repo.attachSession(sessionId);
    if (!attached) return;

    final info = await repo.getBandInfo();
    if (info != null) {
      final adjustedLevels = List<int>.generate(info.numberOfBands, (i) {
        final raw = i < state.bandLevelsMb.length ? state.bandLevelsMb[i] : 0;
        return raw.clamp(info.minLevelMb, info.maxLevelMb);
      });
      state = state.copyWith(
        centerFreqsHz: info.centerFreqsHz,
        minLevelMb: info.minLevelMb,
        maxLevelMb: info.maxLevelMb,
        bandLevelsMb: adjustedLevels,
        bassBoostSupported: info.bassBoostSupported,
      );
    }

    await _applyAllNative(state);
  }

  Future<void> _applyAllNative(EqualizerState target) async {
    final repo = ref.read(equalizerRepositoryProvider);
    for (var i = 0; i < target.bandLevelsMb.length; i++) {
      await repo.setBandLevel(i, target.bandLevelsMb[i]);
    }
    await repo.setBassBoost(_percentToStrength(target.bassBoostPercent));
    await repo.setEnabled(target.isEnabled);
  }

  int _percentToStrength(int percent) {
    return (percent.clamp(0, 100) * 10).clamp(0, 1000);
  }

  Future<void> toggleEnabled(bool enabled) async {
    final next = state.copyWith(isEnabled: enabled);
    state = next;
    final repo = ref.read(equalizerRepositoryProvider);
    await repo.setEnabled(enabled);
    if (enabled) {
      await _applyAllNative(next);
    }
    await repo.saveState(next);
  }

  Future<void> selectPreset(EqualizerPreset preset) async {
    final count = state.bandLevelsMb.length;
    final nextLevels = List<int>.generate(count, (i) {
      final val = i < preset.bandLevelsMb.length ? preset.bandLevelsMb[i] : 0;
      return val.clamp(state.minLevelMb, state.maxLevelMb);
    });

    final next = state.copyWith(
      selectedPreset: preset.name,
      bandLevelsMb: nextLevels,
      bassBoostPercent: preset.bassBoostPercent.clamp(0, 100),
    );
    state = next;

    final repo = ref.read(equalizerRepositoryProvider);
    for (var i = 0; i < nextLevels.length; i++) {
      await repo.setBandLevel(i, nextLevels[i]);
    }
    await repo.setBassBoost(_percentToStrength(next.bassBoostPercent));
    await repo.saveState(next);
  }

  Future<void> setBandLevel(int bandIndex, int levelMb) async {
    if (bandIndex < 0 || bandIndex >= state.bandLevelsMb.length) return;
    final clamped = levelMb.clamp(state.minLevelMb, state.maxLevelMb);
    final updated = List<int>.from(state.bandLevelsMb);
    updated[bandIndex] = clamped;

    final next = state.copyWith(
      selectedPreset: EqualizerPreset.customName,
      bandLevelsMb: updated,
    );
    state = next;

    final repo = ref.read(equalizerRepositoryProvider);
    await repo.setBandLevel(bandIndex, clamped);
    await repo.saveState(next);
  }

  Future<void> setBassBoostPercent(int percent) async {
    final clamped = percent.clamp(0, 100);
    final next = state.copyWith(
      selectedPreset: EqualizerPreset.customName,
      bassBoostPercent: clamped,
    );
    state = next;

    final repo = ref.read(equalizerRepositoryProvider);
    await repo.setBassBoost(_percentToStrength(clamped));
    await repo.saveState(next);
  }

  Future<void> reset() async {
    final normal = EqualizerPreset.defaults.first;
    await selectPreset(normal);
  }
}

final equalizerControllerProvider =
    NotifierProvider<EqualizerNotifier, EqualizerState>(
  EqualizerNotifier.new,
);
