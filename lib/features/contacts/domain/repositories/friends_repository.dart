import '../../../../core/networking/request_manager/request_result.dart';
import '../entities/friend_snapshot.dart';

abstract interface class FriendsRepository {
  Future<RequestResult<FriendSnapshot>> fetchSnapshot(String currentUserId);

  Future<RequestResult<void>> sendRequest({
    required String currentUserId,
    required String targetUserId,
  });

  Future<RequestResult<void>> acceptRequest({required String requesterId});

  Future<RequestResult<void>> removeOrCancel({
    required String currentUserId,
    required String otherUserId,
  });
}
