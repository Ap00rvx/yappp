import '../../../../core/networking/request_manager/request_result.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../domain/entities/circle_member.dart';
import '../../domain/repositories/groups_repository.dart';
import '../datasources/groups_remote_datasource.dart';

final class GroupsRepositoryImpl implements GroupsRepository {
  const GroupsRepositoryImpl(this._remote);

  final GroupsRemoteDataSource _remote;

  @override
  Future<RequestResult<Conversation>> createCircle({
    required String title,
    String description = '',
    required List<String> friendMemberIds,
  }) => _remote.createCircle(
    title: title,
    description: description,
    friendMemberIds: friendMemberIds,
  );

  @override
  Future<RequestResult<List<CircleMember>>> fetchMembers(String circleId) =>
      _remote.fetchMembers(circleId);

  @override
  Future<RequestResult<void>> addMember({
    required String circleId,
    required String friendUserId,
  }) => _remote.addMember(circleId: circleId, friendUserId: friendUserId);

  @override
  Future<RequestResult<void>> removeMember({
    required String circleId,
    required String userId,
  }) => _remote.removeMember(circleId: circleId, userId: userId);
}
