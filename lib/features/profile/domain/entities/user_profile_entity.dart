import 'package:flutter/foundation.dart';

@immutable
class UserProfileEntity {
  const UserProfileEntity({
    this.name = '',
    this.avatarPath,
    this.hideShortAndWhatsappAudio = false,
  });

  final String name;
  final String? avatarPath;
  final bool hideShortAndWhatsappAudio;

  bool get hasName => name.trim().isNotEmpty;

  UserProfileEntity copyWith({
    String? name,
    String? avatarPath,
    bool clearAvatar = false,
    bool? hideShortAndWhatsappAudio,
  }) {
    return UserProfileEntity(
      name: name ?? this.name,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      hideShortAndWhatsappAudio:
          hideShortAndWhatsappAudio ?? this.hideShortAndWhatsappAudio,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfileEntity &&
        other.name == name &&
        other.avatarPath == avatarPath &&
        other.hideShortAndWhatsappAudio == hideShortAndWhatsappAudio;
  }

  @override
  int get hashCode =>
      Object.hash(name, avatarPath, hideShortAndWhatsappAudio);
}
