import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/friend_snapshot.dart';
import '../../domain/repositories/friends_repository.dart';
import '../datasources/friends_remote_datasource.dart';

final class FriendsRepositoryImpl implements FriendsRepository {
  final FriendsRemoteDataSource _remote;
  const FriendsRepositoryImpl(this._remote);

  @override
  Future<RequestResult<FriendSnapshot>> fetchSnapshot(String currentUserId) =>
      _remote.fetchSnapshot(currentUserId);

  @override
  Future<RequestResult<void>> sendRequest({
    required String currentUserId,
    required String targetUserId,
  }) => _remote.sendRequest(
    currentUserId: currentUserId,
    targetUserId: targetUserId,
  );

  @override
  Future<RequestResult<void>> acceptRequest({required String requesterId}) =>
      _remote.acceptRequest(requesterId: requesterId);

  @override
  Future<RequestResult<void>> removeOrCancel({
    required String currentUserId,
    required String otherUserId,
  }) => _remote.removeOrCancel(
    currentUserId: currentUserId,
    otherUserId: otherUserId,
  );
}
