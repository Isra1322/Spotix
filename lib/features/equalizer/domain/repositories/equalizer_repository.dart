import '../entities/equalizer_state.dart';

abstract interface class EqualizerRepository {
  Future<EqualizerState> loadSavedState();
  Future<void> saveState(EqualizerState state);
  Future<bool> attachSession(int sessionId);
  Future<void> setEnabled(bool enabled);
  Future<void> setBandLevel(int band, int levelMb);
  Future<void> setBassBoost(int strength);
  Future<EqualizerBandInfo?> getBandInfo();
}
