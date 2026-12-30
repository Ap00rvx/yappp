import 'package:equatable/equatable.dart';

import '../../../../shared/enums/conversation_type.dart';
import '../../../profile/domain/entities/user_profile.dart';

final class Conversation extends Equatable {
  const Conversation({
    required this.id,
    required this.type,
    this.title,
    this.avatarUrl,
    this.lastMessageAt,
    this.lastMessagePreview,
    this.otherUser,
    this.isMuted = false,
    this.isPinned = false,
  });

  final String id;
  final ConversationType type;
  final String? title;
  final String? avatarUrl;
  final DateTime? lastMessageAt;
  final String? lastMessagePreview;
  final UserProfile? otherUser;
  final bool isMuted;
  final bool isPinned;

  String get displayTitle {
    if (title != null && title!.trim().isNotEmpty) return title!.trim();
    if (otherUser != null) return otherUser!.effectiveName;
    return type == ConversationType.group ? 'Circle' : 'Direct chat';
  }

  String get initials {
    if (otherUser != null) return otherUser!.initials;
    final parts = displayTitle
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return displayTitle.length >= 2
        ? displayTitle.substring(0, 2).toUpperCase()
        : displayTitle.toUpperCase();
  }

  @override
  List<Object?> get props => [
    id,
    type,
    title,
    avatarUrl,
    lastMessageAt,
    lastMessagePreview,
    otherUser,
    isMuted,
    isPinned,
  ];
}
