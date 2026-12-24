import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/user_profile_entity.dart';

abstract interface class ProfileLocalDataSource {
  Future<UserProfileEntity> getProfile();
  Future<void> saveName(String name);
  Future<String?> saveAvatarFromSource(String sourcePath);
  Future<void> removeAvatar();
  Future<void> setHideShortAndWhatsappAudio(bool value);
}

class ProfileLocalDataSourceImpl implements ProfileLocalDataSource {
  static const _keyName = 'profile_user_name';
  static const _keyAvatarPath = 'profile_avatar_path';
  static const _keyHideShortWhatsapp = 'profile_hide_short_whatsapp_audio';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<UserProfileEntity> getProfile() async {
    final prefs = await _prefs;
    final name = prefs.getString(_keyName) ?? '';
    final storedAvatar = prefs.getString(_keyAvatarPath);
    final hideShortWhatsapp = prefs.getBool(_keyHideShortWhatsapp) ?? false;

    String? validAvatarPath;
    if (storedAvatar != null && storedAvatar.isNotEmpty) {
      if (File(storedAvatar).existsSync()) {
        validAvatarPath = storedAvatar;
      } else {
        await prefs.remove(_keyAvatarPath);
      }
    }

    return UserProfileEntity(
      name: name,
      avatarPath: validAvatarPath,
      hideShortAndWhatsappAudio: hideShortWhatsapp,
    );
  }

  @override
  Future<void> saveName(String name) async {
    final prefs = await _prefs;
    await prefs.setString(_keyName, name.trim());
  }

  @override
  Future<String?> saveAvatarFromSource(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!sourceFile.existsSync()) return null;

    final docsDir = await getApplicationDocumentsDirectory();
    final ext = p.extension(sourcePath).isNotEmpty
        ? p.extension(sourcePath)
        : '.jpg';
    final fileName =
        'profile_avatar_${DateTime.now().millisecondsSinceEpoch}$ext';
    final targetPath = p.join(docsDir.path, fileName);

    final prefs = await _prefs;
    final previousPath = prefs.getString(_keyAvatarPath);

    await sourceFile.copy(targetPath);
    await prefs.setString(_keyAvatarPath, targetPath);

    if (previousPath != null &&
        previousPath != targetPath &&
        File(previousPath).existsSync()) {
      try {
        await File(previousPath).delete();
      } catch (_) {}
    }

    return targetPath;
  }

  @override
  Future<void> removeAvatar() async {
    final prefs = await _prefs;
    final previousPath = prefs.getString(_keyAvatarPath);
    await prefs.remove(_keyAvatarPath);

    if (previousPath != null && File(previousPath).existsSync()) {
      try {
        await File(previousPath).delete();
      } catch (_) {}
    }
  }

  @override
  Future<void> setHideShortAndWhatsappAudio(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_keyHideShortWhatsapp, value);
  }
}
