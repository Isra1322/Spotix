import '../../domain/entities/equalizer_state.dart';
import '../../domain/repositories/equalizer_repository.dart';
import '../datasources/equalizer_local_datasource.dart';

class EqualizerRepositoryImpl implements EqualizerRepository {
  const EqualizerRepositoryImpl(this._localDataSource);

  final EqualizerLocalDataSource _localDataSource;

  @override
  Future<EqualizerState> loadSavedState() => _localDataSource.loadSavedState();

  @override
  Future<void> saveState(EqualizerState state) =>
      _localDataSource.saveState(state);

  @override
  Future<bool> attachSession(int sessionId) =>
      _localDataSource.attachSession(sessionId);

  @override
  Future<void> setEnabled(bool enabled) =>
      _localDataSource.setEnabled(enabled);

  @override
  Future<void> setBandLevel(int band, int levelMb) =>
      _localDataSource.setBandLevel(band, levelMb);

  @override
  Future<void> setBassBoost(int strength) =>
      _localDataSource.setBassBoost(strength);

  @override
  Future<EqualizerBandInfo?> getBandInfo() => _localDataSource.getBandInfo();
}
