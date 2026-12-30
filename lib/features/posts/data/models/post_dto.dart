import '../../domain/entities/post.dart';

final class PostDto {
  const PostDto._();

  static Post fromJson(Map<String, Object?> json) {
    final profile = json['profiles'] as Map<String, Object?>?;
    final displayName = (profile?['display_name'] as String?)?.trim();
    final username = (profile?['username'] as String?)?.trim();
    final avatarUrl = (profile?['avatar_url'] as String?)?.trim();
    final resolvedName = (displayName != null && displayName.isNotEmpty)
        ? displayName
        : (username != null && username.isNotEmpty ? username : 'Friend');
    final resolvedHandle = (username != null && username.isNotEmpty)
        ? '@$username'
        : '@yappp';
    final createdAtRaw = json['created_at'] as String?;

    return Post(
      id: json['id']! as String,
      authorId: json['author_id']! as String,
      authorHandle: resolvedHandle,
      authorName: resolvedName,
      authorAvatarUrl: (avatarUrl != null && avatarUrl.isNotEmpty)
          ? avatarUrl
          : null,
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      tone: (json['tone'] as String?) ?? 'Formal',
      mediaType: (json['media_type'] as String?) ?? 'text',
      durationSeconds: json['duration_seconds'] as int?,
      imageUrl: json['image_url'] as String?,
      audioUrl: json['audio_url'] as String?,
      cardColorIndex: (json['card_color_index'] as int?) ?? 0,
      createdAt: createdAtRaw == null
          ? DateTime.now().toUtc()
          : DateTime.parse(createdAtRaw).toUtc(),
    );
  }
}
