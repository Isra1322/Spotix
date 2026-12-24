import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../songs/presentation/providers/songs_provider.dart';
import '../../data/datasources/profile_local_datasource.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/entities/user_profile_entity.dart';
import '../../domain/repositories/profile_repository.dart';

final profileLocalDataSourceProvider = Provider<ProfileLocalDataSource>((ref) {
  return ProfileLocalDataSourceImpl();
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(profileLocalDataSourceProvider));
});

class ProfileNotifier extends AsyncNotifier<UserProfileEntity> {
  @override
  Future<UserProfileEntity> build() {
    return ref.read(profileRepositoryProvider).getProfile();
  }

  Future<void> saveName(String name) async {
    final trimmed = name.trim();
    await ref.read(profileRepositoryProvider).saveName(trimmed);
    final current = state.value ?? const UserProfileEntity();
    state = AsyncData(current.copyWith(name: trimmed));
  }

  Future<void> updateAvatar(String sourcePath) async {
    final savedPath = await ref
        .read(profileRepositoryProvider)
        .saveAvatarFromSource(sourcePath);
    if (savedPath == null) return;
    final current = state.value ?? const UserProfileEntity();
    state = AsyncData(current.copyWith(avatarPath: savedPath));
  }

  Future<void> removeAvatar() async {
    await ref.read(profileRepositoryProvider).removeAvatar();
    final current = state.value ?? const UserProfileEntity();
    state = AsyncData(current.copyWith(clearAvatar: true));
  }

  Future<void> setHideShortAndWhatsappAudio(bool value) async {
    await ref
        .read(profileRepositoryProvider)
        .setHideShortAndWhatsappAudio(value);
    final current = state.value ?? const UserProfileEntity();
    state = AsyncData(current.copyWith(hideShortAndWhatsappAudio: value));
    await ref.read(songsControllerProvider.notifier).refreshSongs();
  }
}

final profileControllerProvider =
    AsyncNotifierProvider<ProfileNotifier, UserProfileEntity>(
  ProfileNotifier.new,
);
