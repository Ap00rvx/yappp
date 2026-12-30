import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../../../shared/enums/conversation_type.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../../profile/data/models/profile_dto.dart';
import '../../domain/entities/circle_member.dart';

final class GroupsRemoteDataSource {
  const GroupsRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  Future<RequestResult<Conversation>> createCircle({
    required String title,
    String description = '',
    required List<String> friendMemberIds,
  }) {
    return _dbAdapter.run<Conversation>(
      metadata: const RequestMetadata(
        operationName: 'groups.createCircle',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'groups',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final raw = await client.rpc<Map<String, Object?>>(
          'create_circle',
          params: {
            'p_title': title.trim(),
            'p_description': description.trim(),
            'p_member_ids': friendMemberIds,
          },
        );
        return Conversation(
          id: raw['id']! as String,
          type: ConversationType.group,
          title: raw['title'] as String?,
        );
      },
    );
  }

  Future<RequestResult<List<CircleMember>>> fetchMembers(String circleId) {
    return _dbAdapter.run<List<CircleMember>>(
      metadata: RequestMetadata(
        operationName: 'groups.fetchMembers',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'groups.members:$circleId',
        featureTag: 'groups',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final rows = await client
            .from(SupabaseTables.conversationMembers)
            .select('role, profiles(*)')
            .eq('conversation_id', circleId)
            .isFilter('left_at', null);

        final members = <CircleMember>[];
        for (final row in rows) {
          final profileMap = row['profiles'] as Map<String, Object?>?;
          if (profileMap == null) continue;
          final roleRaw = (row['role'] as String?) ?? 'member';
          final role = switch (roleRaw) {
            'owner' => CircleRole.owner,
            'admin' => CircleRole.admin,
            _ => CircleRole.member,
          };
          members.add(
            CircleMember(profile: ProfileDto.fromJson(profileMap), role: role),
          );
        }
        return members;
      },
    );
  }

  Future<RequestResult<void>> addMember({
    required String circleId,
    required String friendUserId,
  }) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'groups.addMember',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'groups',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client.rpc<void>(
          'add_circle_member',
          params: {'p_circle_id': circleId, 'p_user_id': friendUserId},
        );
      },
    );
  }

  Future<RequestResult<void>> removeMember({
    required String circleId,
    required String userId,
  }) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'groups.removeMember',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'groups',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client.rpc<void>(
          'remove_circle_member',
          params: {'p_circle_id': circleId, 'p_user_id': userId},
        );
      },
    );
  }
}
