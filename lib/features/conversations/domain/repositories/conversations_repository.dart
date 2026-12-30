import '../../../../core/networking/request_manager/request_result.dart';
import '../entities/conversation.dart';

abstract interface class ConversationsRepository {
  Future<RequestResult<List<Conversation>>> fetchConversations(String userId);

  Future<RequestResult<Conversation>> getOrCreateDirectConversation({
    required String currentUserId,
    required String otherUserId,
  });
}
