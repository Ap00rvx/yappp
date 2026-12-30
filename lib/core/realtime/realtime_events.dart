import 'package:equatable/equatable.dart';

/// Typed events emitted by `RealtimeManager` (keeps `supabase_flutter` out of
/// domain and presentation layers).
sealed class RealtimeEvent extends Equatable {
  const RealtimeEvent();

  @override
  List<Object?> get props => const [];
}

final class RealtimeMessageEvent extends RealtimeEvent {
  const RealtimeMessageEvent({
    required this.conversationId,
    required this.payload,
    required this.isUpdate,
  });

  final String conversationId;
  final Map<String, Object?> payload;
  final bool isUpdate;

  @override
  List<Object?> get props => [conversationId, payload, isUpdate];
}

final class RealtimeTypingEvent extends RealtimeEvent {
  const RealtimeTypingEvent({
    required this.conversationId,
    required this.userId,
    required this.isTyping,
  });

  final String conversationId;
  final String userId;
  final bool isTyping;

  @override
  List<Object?> get props => [conversationId, userId, isTyping];
}

final class RealtimeReadReceiptEvent extends RealtimeEvent {
  const RealtimeReadReceiptEvent({
    required this.conversationId,
    required this.userId,
    required this.messageId,
    required this.readAt,
  });

  final String conversationId;
  final String userId;
  final String messageId;
  final DateTime readAt;

  @override
  List<Object?> get props => [conversationId, userId, messageId, readAt];
}

final class RealtimeReconnectedEvent extends RealtimeEvent {
  const RealtimeReconnectedEvent(this.conversationId);
  final String conversationId;

  @override
  List<Object?> get props => [conversationId];
}
