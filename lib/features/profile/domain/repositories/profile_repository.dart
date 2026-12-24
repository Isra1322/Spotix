import '../entities/user_profile_entity.dart';

abstract interface class ProfileRepository {
  Future<UserProfileEntity> getProfile();
  Future<void> saveName(String name);
  Future<String?> saveAvatarFromSource(String sourcePath);
  Future<void> removeAvatar();
  Future<void> setHideShortAndWhatsappAudio(bool value);
}
