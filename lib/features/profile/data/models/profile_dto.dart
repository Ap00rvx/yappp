import '../../domain/entities/user_profile.dart';

/// Maps Supabase `profiles` rows to domain [UserProfile] entities.
final class ProfileDto {
  const ProfileDto._();

  static UserProfile fromJson(Map<String, Object?> json) {
    return UserProfile(
      id: json['id']! as String,
      username: json['username'] as String?,
      displayName: (json['display_name'] as String?) ?? '',
      bio: (json['bio'] as String?) ?? '',
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}
