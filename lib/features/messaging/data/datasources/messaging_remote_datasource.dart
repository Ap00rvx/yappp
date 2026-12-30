import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../../../shared/models/paginated_result.dart';
import '../../domain/entities/message.dart';
import '../models/message_dto.dart';

final class MessagingRemoteDataSource {
  const MessagingRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  Future<RequestResult<PaginatedResult<Message>>> fetchMessages({
    required String conversationId,
    required String currentUserId,
    String? beforeIso,
    int limit = 30,
  }) {
    return _dbAdapter.run<PaginatedResult<Message>>(
      metadata: RequestMetadata(
        operationName: 'messaging.fetchMessages',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'messages:$conversationId:${beforeIso ?? 'latest'}',
        featureTag: 'messaging',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        var query = client
            .from(SupabaseTables.messages)
            .select()
            .eq('conversation_id', conversationId);

        if (beforeIso != null) {
          query = query.lt('created_at', beforeIso);
        }

        final rows = await query
            .order('created_at', ascending: false)
            .limit(limit + 1);

        final hasMore = rows.length > limit;
        final pageRows = hasMore ? rows.take(limit).toList() : rows;

        final messageIds = pageRows
            .map((r) => r['id']! as String)
            .toList(growable: false);

        final countsByMessage = <String, Map<String, int>>{};
        final mineByMessage = <String, Set<String>>{};

        if (messageIds.isNotEmpty) {
          final reactionRows = await client
              .from(SupabaseTables.messageReactions)
              .select('message_id, user_id, emoji')
              .inFilter('message_id', messageIds);

          for (final r in reactionRows) {
            final msgId = r['message_id']! as String;
            final userId = r['user_id']! as String;
            final emoji = r['emoji']! as String;

            final counts = countsByMessage.putIfAbsent(msgId, () => {});
            counts[emoji] = (counts[emoji] ?? 0) + 1;

            if (userId == currentUserId) {
              mineByMessage.putIfAbsent(msgId, () => {}).add(emoji);
            }
          }
        }

        final messages = pageRows
            .map(
              (row) => MessageDto.fromJson(
                row,
                reactions: countsByMessage[row['id']] ?? const {},
                myReactions: mineByMessage[row['id']] ?? const {},
              ),
            )
            .toList(growable: false);

        return PaginatedResult<Message>(
          items: messages,
          hasMore: hasMore,
          nextCursor: messages.isEmpty
              ? null
              : messages.last.createdAt.toIso8601String(),
        );
      },
    );
  }

  Future<RequestResult<Message>> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String clientMessageId,
    required String body,
    String type = 'text',
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    return _dbAdapter.run<Message>(
      metadata: RequestMetadata(
        operationName: 'messaging.sendMessage',
        operationType: RequestOperationType.supabaseDb,
        idempotencyKey: clientMessageId,
        featureTag: 'messaging',
        isMutation: true,
        persistWhenOffline: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final row = await client
            .from(SupabaseTables.messages)
            .upsert({
              'conversation_id': conversationId,
              'sender_id': senderId,
              'client_message_id': clientMessageId,
              'type': type,
              'body': body,
              'metadata': metadata,
            }, onConflict: 'conversation_id,sender_id,client_message_id')
            .select()
            .single();
        return MessageDto.fromJson(row);
      },
    );
  }

  Future<RequestResult<void>> toggleReaction({
    required String conversationId,
    required String messageId,
    required String userId,
    required String emoji,
    required bool add,
  }) {
    return _dbAdapter.run<void>(
      metadata: RequestMetadata(
        operationName: 'messaging.toggleReaction',
        operationType: RequestOperationType.supabaseDb,
        idempotencyKey: 'react:$messageId:$userId:$emoji:$add',
        featureTag: 'messaging',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        if (add) {
          await client.from(SupabaseTables.messageReactions).upsert({
            'conversation_id': conversationId,
            'message_id': messageId,
            'user_id': userId,
            'emoji': emoji,
          });
        } else {
          await client
              .from(SupabaseTables.messageReactions)
              .delete()
              .eq('message_id', messageId)
              .eq('user_id', userId)
              .eq('emoji', emoji);
        }
      },
    );
  }

  Future<RequestResult<Message>> editMessage({
    required String messageId,
    required String body,
  }) {
    return _dbAdapter.run<Message>(
      metadata: const RequestMetadata(
        operationName: 'messaging.editMessage',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'messaging',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final row = await client
            .from(SupabaseTables.messages)
            .update({
              'body': body.trim(),
              'edited_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', messageId)
            .select()
            .single();
        return MessageDto.fromJson(row);
      },
    );
  }

  Future<RequestResult<void>> deleteMessage(String messageId) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'messaging.deleteMessage',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'messaging',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client
            .from(SupabaseTables.messages)
            .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
            .eq('id', messageId);
      },
    );
  }
}
