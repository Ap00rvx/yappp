import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../shared/models/paginated_result.dart';
import '../entities/message.dart';

abstract interface class MessagingRepository {
  Future<RequestResult<PaginatedResult<Message>>> fetchMessages({
    required String conversationId,
    required String currentUserId,
    String? beforeIso,
    int limit = 30,
  });

  /// Sends a message idempotently using [clientMessageId].
  Future<RequestResult<Message>> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String clientMessageId,
    required String body,
    String type = 'text',
    Map<String, Object?> metadata = const <String, Object?>{},
  });

  Future<RequestResult<void>> toggleReaction({
    required String conversationId,
    required String messageId,
    required String userId,
    required String emoji,
    required bool add,
  });

  Future<RequestResult<Message>> editMessage({
    required String messageId,
    required String body,
  });

  Future<RequestResult<void>> deleteMessage(String messageId);
}
