import '../../../contacts/domain/entities/friend_snapshot.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../entities/circle_member.dart';

/// Centralized domain policy enforcing `yappp`'s circle membership rules:
/// - Only **accepted friends** can be added to a circle.
/// - Only the circle **owner or admin** can invite or remove other members.
/// - Any member can always leave themselves.
///
/// The PostgreSQL RPCs in `0009_circles_and_notifications.sql` mirror these
/// exact checks as the authoritative security boundary.
final class MembershipEligibilityPolicy {
  const MembershipEligibilityPolicy();

  /// Returns accepted friends who are not already in [existingMemberIds].
  List<UserProfile> eligibleFriends({
    required FriendSnapshot snapshot,
    Set<String> existingMemberIds = const <String>{},
  }) {
    return snapshot.acceptedFriends
        .where((friend) => !existingMemberIds.contains(friend.id))
        .toList(growable: false);
  }

  /// Whether [candidateUserId] is allowed to be invited to a circle.
  bool canAddToCircle({
    required FriendSnapshot snapshot,
    required String candidateUserId,
    required CircleRole? callerRole,
  }) {
    final isPrivileged =
        callerRole == CircleRole.owner || callerRole == CircleRole.admin;
    if (!isPrivileged) return false;
    return snapshot.statusFor(candidateUserId) == FriendshipStatus.accepted;
  }

  /// Whether [callerId] with [callerRole] can remove [targetUserId].
  bool canRemoveMember({
    required String callerId,
    required CircleRole? callerRole,
    required String targetUserId,
  }) {
    if (callerId == targetUserId) return true; // Self leave
    return callerRole == CircleRole.owner || callerRole == CircleRole.admin;
  }
}
