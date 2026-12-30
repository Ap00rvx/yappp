import 'package:equatable/equatable.dart';

/// Pure domain entity representing a user-authored social post or voice note.
final class Post extends Equatable {
  const Post({
    required this.id,
    required this.authorId,
    required this.authorHandle,
    required this.authorName,
    this.authorAvatarUrl,
    required this.title,
    required this.body,
    required this.createdAt,
    this.tone = 'Formal',
    this.mediaType = 'text',
    this.durationSeconds,
    this.imageUrl,
    this.audioUrl,
    this.cardColorIndex = 0,
    this.isPending = false,
  });

  final String id;
  final String authorId;
  final String authorHandle;
  final String authorName;
  final String? authorAvatarUrl;
  final String title;
  final String body;
  final String tone;
  final String mediaType;
  final int? durationSeconds;
  final String? imageUrl;
  final String? audioUrl;
  final int cardColorIndex;
  final DateTime createdAt;
  final bool isPending;

  bool get isVoice => mediaType == 'voice';

  String get formattedDate {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${createdAt.day} ${months[createdAt.month - 1]} ${createdAt.year}';
  }

  String get formattedDuration {
    final secs = durationSeconds ?? 0;
    final m = secs ~/ 60;
    final s = secs % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String get initials {
    final parts = authorName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return authorName.length >= 2
        ? authorName.substring(0, 2).toUpperCase()
        : authorName.toUpperCase();
  }

  @override
  List<Object?> get props => [
    id,
    authorId,
    authorHandle,
    authorName,
    authorAvatarUrl,
    title,
    body,
    tone,
    mediaType,
    durationSeconds,
    imageUrl,
    audioUrl,
    cardColorIndex,
    createdAt,
    isPending,
  ];
}
