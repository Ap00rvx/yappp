import '../../features/messaging/domain/entities/message.dart';
import '../../shared/enums/message_status.dart';

/// Entity-specific conflict resolution policies (never blind last-write-wins).
final class ConflictResolver {
  const ConflictResolver();

  /// Reconciles an incoming/server [Message] against an existing local copy.
  ///
  /// - Deduplicates by `clientMessageId` or `id`.
  /// - Server `id` and `createdAt` win over optimistic local timestamps.
  /// - Soft-delete tombstones (`deletedAt`) are sticky and cannot resurrect.
  /// - Newer `editedAt` wins for edits.
  Message resolveMessage({required Message local, required Message incoming}) {
    final effectiveDeletedAt = local.deletedAt ?? incoming.deletedAt;
    final incomingIsNewerEdit =
        incoming.editedAt != null &&
        (local.editedAt == null || incoming.editedAt!.isAfter(local.editedAt!));

    final effectiveBody = effectiveDeletedAt != null
        ? ''
        : (incomingIsNewerEdit ? incoming.body : local.body);

    return Message(
      id: incoming.id,
      clientMessageId: incoming.clientMessageId,
      conversationId: incoming.conversationId,
      senderId: incoming.senderId,
      body: effectiveBody,
      type: incoming.type,
      createdAt: incoming.createdAt,
      status: _resolveStatus(local.status, incoming.status),
      reactions: incoming.reactions.isEmpty
          ? local.reactions
          : incoming.reactions,
      myReactions: incoming.myReactions.isEmpty
          ? local.myReactions
          : incoming.myReactions,
      editedAt: incomingIsNewerEdit ? incoming.editedAt : local.editedAt,
      deletedAt: effectiveDeletedAt,
    );
  }

  /// Monotonic forward-only read cursor comparison.
  DateTime resolveReadCursor({
    required DateTime? existing,
    required DateTime incoming,
  }) {
    if (existing == null || incoming.isAfter(existing)) {
      return incoming;
    }
    return existing;
  }

  MessageStatus _resolveStatus(MessageStatus a, MessageStatus b) {
    // Delivered/Read monotonically advance past Sent/Sending.
    int rank(MessageStatus status) => switch (status) {
      MessageStatus.failed => 0,
      MessageStatus.sending => 1,
      MessageStatus.sent => 2,
      MessageStatus.delivered => 3,
      MessageStatus.read => 4,
    };
    return rank(b) >= rank(a) ? b : a;
  }
}
