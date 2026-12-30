import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/conversations_repository.dart';
import '../datasources/conversations_remote_datasource.dart';

final class ConversationsRepositoryImpl implements ConversationsRepository {
  const ConversationsRepositoryImpl(this._remote);

  final ConversationsRemoteDataSource _remote;

  @override
  Future<RequestResult<List<Conversation>>> fetchConversations(String userId) =>
      _remote.fetchConversations(userId);

  @override
  Future<RequestResult<Conversation>> getOrCreateDirectConversation({
    required String currentUserId,
    required String otherUserId,
  }) => _remote.getOrCreateDirectConversation(
    currentUserId: currentUserId,
    otherUserId: otherUserId,
  );
}
