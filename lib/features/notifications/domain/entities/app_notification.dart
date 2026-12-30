import 'package:equatable/equatable.dart';

enum AppNotificationType { contact, group, message, reaction }

final class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.recipientId,
    required this.type,
    required this.createdAt,
    this.actorId,
    this.payload = const <String, Object?>{},
    this.readAt,
  });

  final String id;
  final String recipientId;
  final String? actorId;
  final AppNotificationType type;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isUnread => readAt == null;

  String get title => switch (type) {
    AppNotificationType.contact =>
      '${payload['requester_name'] ?? 'Someone'} sent a friend request',
    AppNotificationType.group =>
      '${payload['actor_name'] ?? 'A friend'} added you to ${payload['title'] ?? 'a circle'}',
    AppNotificationType.message => 'New message',
    AppNotificationType.reaction => 'New reaction',
  };

  String? get conversationId => payload['conversation_id'] as String?;
  String? get requesterId => (payload['requester_id'] as String?) ?? actorId;

  AppNotification copyWith({DateTime? readAt}) => AppNotification(
    id: id,
    recipientId: recipientId,
    actorId: actorId,
    type: type,
    payload: payload,
    createdAt: createdAt,
    readAt: readAt ?? this.readAt,
  );

  @override
  List<Object?> get props => [
    id,
    recipientId,
    actorId,
    type,
    payload,
    createdAt,
    readAt,
  ];
}
