import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../../profile/data/models/profile_dto.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/friend_snapshot.dart';

final class FriendsRemoteDataSource {
  const FriendsRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  Future<RequestResult<FriendSnapshot>> fetchSnapshot(String currentUserId) {
    return _dbAdapter.run<FriendSnapshot>(
      metadata: RequestMetadata(
        operationName: 'friends.snapshot',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'friends.snapshot:$currentUserId',
        featureTag: 'contacts',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final rows = await client
            .from(SupabaseTables.userContacts)
            .select('owner_id, contact_id, status')
            .or('owner_id.eq.$currentUserId,contact_id.eq.$currentUserId');

        final statusByUser = <String, FriendshipStatus>{};
        final acceptedIds = <String>{};
        final incomingIds = <String>{};

        for (final row in rows) {
          final ownerId = row['owner_id']! as String;
          final contactId = row['contact_id']! as String;
          final status = (row['status'] as String?) ?? 'pending';

          if (status == 'accepted') {
            final otherId = ownerId == currentUserId ? contactId : ownerId;
            statusByUser[otherId] = FriendshipStatus.accepted;
            acceptedIds.add(otherId);
          } else if (ownerId == currentUserId) {
            statusByUser[contactId] = FriendshipStatus.outgoingPending;
          } else if (contactId == currentUserId) {
            statusByUser[ownerId] = FriendshipStatus.incomingPending;
            incomingIds.add(ownerId);
          }
        }

        final neededIds = {...acceptedIds, ...incomingIds}.toList();
        final profileMap = <String, UserProfile>{};
        if (neededIds.isNotEmpty) {
          final profileRows = await client
              .from(SupabaseTables.profiles)
              .select()
              .inFilter('id', neededIds);
          for (final p in profileRows) {
            final profile = ProfileDto.fromJson(p);
            profileMap[profile.id] = profile;
          }
        }

        return FriendSnapshot(
          acceptedFriends: acceptedIds
              .map((id) => profileMap[id])
              .whereType<UserProfile>()
              .toList(growable: false),
          incomingRequests: incomingIds
              .map((id) => profileMap[id])
              .whereType<UserProfile>()
              .toList(growable: false),
          statusByUserId: statusByUser,
        );
      },
    );
  }

  Future<RequestResult<void>> sendRequest({
    required String currentUserId,
    required String targetUserId,
  }) {
    return _dbAdapter.run<void>(
      metadata: RequestMetadata(
        operationName: 'friends.sendRequest',
        operationType: RequestOperationType.supabaseDb,
        idempotencyKey: 'friend_req:$currentUserId:$targetUserId',
        featureTag: 'contacts',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client.from(SupabaseTables.userContacts).upsert({
          'owner_id': currentUserId,
          'contact_id': targetUserId,
          'status': 'pending',
        });
      },
    );
  }

  Future<RequestResult<void>> acceptRequest({required String requesterId}) {
    return _dbAdapter.run<void>(
      metadata: RequestMetadata(
        operationName: 'friends.acceptRequest',
        operationType: RequestOperationType.supabaseDb,
        idempotencyKey: 'friend_accept:$requesterId',
        featureTag: 'contacts',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client.rpc<void>(
          'accept_friend_request',
          params: {'p_requester_id': requesterId},
        );
      },
    );
  }

  Future<RequestResult<void>> removeOrCancel({
    required String currentUserId,
    required String otherUserId,
  }) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'friends.removeOrCancel',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'contacts',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client
            .from(SupabaseTables.userContacts)
            .delete()
            .or(
              'and(owner_id.eq.$currentUserId,contact_id.eq.$otherUserId),'
              'and(owner_id.eq.$otherUserId,contact_id.eq.$currentUserId)',
            );
      },
    );
  }
}
