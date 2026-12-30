import '../../domain/entities/message.dart';

/// Maps Supabase `messages` rows into domain [Message] entities.
final class MessageDto {
  const MessageDto._();

  static Message fromJson(
    Map<String, Object?> json, {
    Map<String, int> reactions = const <String, int>{},
    Set<String> myReactions = const <String>{},
  }) {
    final createdAtRaw = json['created_at'] as String?;
    final editedAtRaw = json['edited_at'] as String?;
    final deletedAtRaw = json['deleted_at'] as String?;

    return Message(
      id: json['id']! as String,
      clientMessageId:
          (json['client_message_id'] as String?) ?? (json['id']! as String),
      conversationId: json['conversation_id']! as String,
      senderId: json['sender_id']! as String,
      body: (json['body'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'text',
      metadata: json['metadata'] is Map
          ? Map<String, Object?>.from(json['metadata']! as Map)
          : const <String, Object?>{},
      createdAt: createdAtRaw == null
          ? DateTime.now().toUtc()
          : DateTime.parse(createdAtRaw).toUtc(),
      reactions: reactions,
      myReactions: myReactions,
      editedAt: editedAtRaw == null
          ? null
          : DateTime.tryParse(editedAtRaw)?.toUtc(),
      deletedAt: deletedAtRaw == null
          ? null
          : DateTime.tryParse(deletedAtRaw)?.toUtc(),
    );
  }
}
