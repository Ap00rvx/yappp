import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../shared/models/paginated_result.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/messaging_repository.dart';
import '../datasources/messaging_remote_datasource.dart';

final class MessagingRepositoryImpl implements MessagingRepository {
  const MessagingRepositoryImpl(this._remote);

  final MessagingRemoteDataSource _remote;

  @override
  Future<RequestResult<PaginatedResult<Message>>> fetchMessages({
    required String conversationId,
    required String currentUserId,
    String? beforeIso,
    int limit = 30,
  }) => _remote.fetchMessages(
    conversationId: conversationId,
    currentUserId: currentUserId,
    beforeIso: beforeIso,
    limit: limit,
  );

  @override
  Future<RequestResult<Message>> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String clientMessageId,
    required String body,
    String type = 'text',
    Map<String, Object?> metadata = const <String, Object?>{},
  }) => _remote.sendTextMessage(
    conversationId: conversationId,
    senderId: senderId,
    clientMessageId: clientMessageId,
    body: body,
    type: type,
    metadata: metadata,
  );

  @override
  Future<RequestResult<void>> toggleReaction({
    required String conversationId,
    required String messageId,
    required String userId,
    required String emoji,
    required bool add,
  }) => _remote.toggleReaction(
    conversationId: conversationId,
    messageId: messageId,
    userId: userId,
    emoji: emoji,
    add: add,
  );

  @override
  Future<RequestResult<Message>> editMessage({
    required String messageId,
    required String body,
  }) => _remote.editMessage(messageId: messageId, body: body);

  @override
  Future<RequestResult<void>> deleteMessage(String messageId) =>
      _remote.deleteMessage(messageId);
}
