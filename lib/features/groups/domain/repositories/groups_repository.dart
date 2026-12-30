import '../../../../core/networking/request_manager/request_result.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../entities/circle_member.dart';

abstract interface class GroupsRepository {
  Future<RequestResult<Conversation>> createCircle({
    required String title,
    String description = '',
    required List<String> friendMemberIds,
  });

  Future<RequestResult<List<CircleMember>>> fetchMembers(String circleId);

  Future<RequestResult<void>> addMember({
    required String circleId,
    required String friendUserId,
  });

  Future<RequestResult<void>> removeMember({
    required String circleId,
    required String userId,
  });
}
