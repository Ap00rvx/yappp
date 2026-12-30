import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../../../shared/enums/conversation_type.dart';
import '../../../profile/data/models/profile_dto.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/conversation.dart';

final class ConversationsRemoteDataSource {
  const ConversationsRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  static String buildDirectKey(String userA, String userB) {
    final ids = [userA, userB]..sort();
    return '${ids[0]}:${ids[1]}';
  }

  Future<RequestResult<List<Conversation>>> fetchConversations(String userId) {
    return _dbAdapter.run<List<Conversation>>(
      metadata: RequestMetadata(
        operationName: 'conversations.list',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'conversations.list:$userId',
        featureTag: 'conversations',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final memberships = await client
            .from(SupabaseTables.conversationMembers)
            .select(
              'conversation_id, is_muted, is_pinned, '
              'conversations(id, type, title, avatar_url, last_message_at)',
            )
            .eq('user_id', userId)
            .isFilter('left_at', null);

        final conversations = <Conversation>[];
        final directIds = <String>[];

        for (final row in memberships) {
          final convMap = row['conversations'] as Map<String, Object?>?;
          if (convMap == null) continue;
          final typeRaw = (convMap['type'] as String?) ?? 'direct';
          final id = convMap['id']! as String;
          if (typeRaw == 'direct') directIds.add(id);

          final lastAt = convMap['last_message_at'] as String?;
          conversations.add(
            Conversation(
              id: id,
              type: typeRaw == 'group'
                  ? ConversationType.group
                  : ConversationType.direct,
              title: convMap['title'] as String?,
              avatarUrl: convMap['avatar_url'] as String?,
              lastMessageAt: lastAt == null ? null : DateTime.tryParse(lastAt),
              isMuted: (row['is_muted'] as bool?) ?? false,
              isPinned: (row['is_pinned'] as bool?) ?? false,
            ),
          );
        }

        // Hydrate peer profiles for 1:1 threads.
        final peers = <String, UserProfile>{};
        if (directIds.isNotEmpty) {
          final peerRows = await client
              .from(SupabaseTables.conversationMembers)
              .select('conversation_id, profiles(*)')
              .inFilter('conversation_id', directIds)
              .neq('user_id', userId)
              .isFilter('left_at', null);

          for (final peerRow in peerRows) {
            final convId = peerRow['conversation_id'] as String?;
            final profileMap = peerRow['profiles'] as Map<String, Object?>?;
            if (convId != null && profileMap != null) {
              peers[convId] = ProfileDto.fromJson(profileMap);
            }
          }
        }

        final hydrated =
            conversations.map((c) {
              final peer = peers[c.id];
              if (peer == null) return c;
              return Conversation(
                id: c.id,
                type: c.type,
                title: c.title,
                avatarUrl: peer.avatarUrl ?? c.avatarUrl,
                lastMessageAt: c.lastMessageAt,
                lastMessagePreview: c.lastMessagePreview,
                otherUser: peer,
                isMuted: c.isMuted,
                isPinned: c.isPinned,
              );
            }).toList()..sort((a, b) {
              if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
              final aTime =
                  a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              final bTime =
                  b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
              return bTime.compareTo(aTime);
            });

        return hydrated;
      },
    );
  }

  Future<RequestResult<Conversation>> getOrCreateDirectConversation({
    required String currentUserId,
    required String otherUserId,
  }) {
    final directKey = buildDirectKey(currentUserId, otherUserId);
    return _dbAdapter.run<Conversation>(
      metadata: RequestMetadata(
        operationName: 'conversations.getOrCreateDirect',
        operationType: RequestOperationType.supabaseDb,
        idempotencyKey: 'direct:$directKey',
        featureTag: 'conversations',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final existing = await client
            .from(SupabaseTables.conversations)
            .select()
            .eq('direct_key', directKey)
            .maybeSingle();

        Map<String, Object?> convRow;
        if (existing != null) {
          convRow = existing;
        } else {
          convRow = await client
              .from(SupabaseTables.conversations)
              .insert({
                'type': 'direct',
                'created_by': currentUserId,
                'direct_key': directKey,
              })
              .select()
              .single();

          final convId = convRow['id']! as String;
          await client.from(SupabaseTables.conversationMembers).insert([
            {
              'conversation_id': convId,
              'user_id': currentUserId,
              'role': 'member',
            },
            {
              'conversation_id': convId,
              'user_id': otherUserId,
              'role': 'member',
            },
          ]);
        }

        final peerMap = await client
            .from(SupabaseTables.profiles)
            .select()
            .eq('id', otherUserId)
            .maybeSingle();
        final peer = peerMap == null ? null : ProfileDto.fromJson(peerMap);

        return Conversation(
          id: convRow['id']! as String,
          type: ConversationType.direct,
          title: convRow['title'] as String?,
          otherUser: peer,
        );
      },
    );
  }
}
