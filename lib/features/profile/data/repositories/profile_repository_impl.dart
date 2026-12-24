import '../../domain/entities/user_profile_entity.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_local_datasource.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._localDataSource);

  final ProfileLocalDataSource _localDataSource;

  @override
  Future<UserProfileEntity> getProfile() => _localDataSource.getProfile();

  @override
  Future<void> saveName(String name) => _localDataSource.saveName(name);

  @override
  Future<String?> saveAvatarFromSource(String sourcePath) =>
      _localDataSource.saveAvatarFromSource(sourcePath);

  @override
  Future<void> removeAvatar() => _localDataSource.removeAvatar();

  @override
  Future<void> setHideShortAndWhatsappAudio(bool value) =>
      _localDataSource.setHideShortAndWhatsappAudio(value);
}
