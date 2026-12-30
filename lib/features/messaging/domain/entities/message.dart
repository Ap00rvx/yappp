import 'package:equatable/equatable.dart';

import '../../../../shared/enums/message_status.dart';

/// Pure domain entity representing a chat message.
final class Message extends Equatable {
  const Message({
    required this.id,
    required this.clientMessageId,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.type = 'text',
    this.metadata = const <String, Object?>{},
    this.status = MessageStatus.sent,
    this.reactions = const <String, int>{},
    this.myReactions = const <String>{},
    this.editedAt,
    this.deletedAt,
  });

  final String id;
  final String clientMessageId;
  final String conversationId;
  final String senderId;
  final String body;
  final String type;
  final Map<String, Object?> metadata;
  final DateTime createdAt;
  final MessageStatus status;
  final Map<String, int> reactions;
  final Set<String> myReactions;
  final DateTime? editedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  Message copyWith({
    String? id,
    String? body,
    DateTime? createdAt,
    MessageStatus? status,
    Map<String, int>? reactions,
    Set<String>? myReactions,
    DateTime? editedAt,
    DateTime? deletedAt,
  }) {
    return Message(
      id: id ?? this.id,
      clientMessageId: clientMessageId,
      conversationId: conversationId,
      senderId: senderId,
      body: body ?? this.body,
      type: type,
      metadata: metadata,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      reactions: reactions ?? this.reactions,
      myReactions: myReactions ?? this.myReactions,
      editedAt: editedAt ?? this.editedAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    clientMessageId,
    conversationId,
    senderId,
    body,
    type,
    metadata,
    createdAt,
    status,
    reactions,
    myReactions,
    editedAt,
    deletedAt,
  ];
}
