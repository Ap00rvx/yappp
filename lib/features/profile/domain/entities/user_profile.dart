import 'package:equatable/equatable.dart';

/// Pure domain entity for a user's public profile.
final class UserProfile extends Equatable {
  const UserProfile({
    required this.id,
    this.username,
    required this.displayName,
    this.bio = '',
    this.avatarUrl,
    this.isOnline = false,
  });

  final String id;
  final String? username;
  final String displayName;
  final String bio;
  final String? avatarUrl;
  final bool isOnline;

  String get effectiveName {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (username != null && username!.trim().isNotEmpty) {
      return '@${username!.trim()}';
    }
    return 'yappp member';
  }

  String get initials {
    final parts = effectiveName
        .replaceAll('@', '')
        .split(RegExp(r'[\s._-]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    final clean = effectiveName.replaceAll('@', '');
    return clean.length >= 2
        ? clean.substring(0, 2).toUpperCase()
        : clean.toUpperCase();
  }

  UserProfile copyWith({
    String? username,
    String? displayName,
    String? bio,
    String? avatarUrl,
    bool? isOnline,
  }) {
    return UserProfile(
      id: id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      bio: bio ?? this.bio,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isOnline: isOnline ?? this.isOnline,
    );
  }

  @override
  List<Object?> get props => [
    id,
    username,
    displayName,
    bio,
    avatarUrl,
    isOnline,
  ];
}
