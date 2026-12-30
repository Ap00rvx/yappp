import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/features/contacts/domain/entities/friend_snapshot.dart';
import 'package:yappp/features/groups/domain/entities/circle_member.dart';
import 'package:yappp/features/groups/domain/policies/membership_eligibility_policy.dart';
import 'package:yappp/features/profile/domain/entities/user_profile.dart';

void main() {
  const policy = MembershipEligibilityPolicy();
  const alice = UserProfile(id: 'alice', displayName: 'Alice');
  const bob = UserProfile(id: 'bob', displayName: 'Bob');

  const snapshot = FriendSnapshot(
    acceptedFriends: [alice, bob],
    statusByUserId: {
      'alice': FriendshipStatus.accepted,
      'bob': FriendshipStatus.accepted,
      'stranger': FriendshipStatus.none,
      'pending': FriendshipStatus.outgoingPending,
    },
  );

  group('MembershipEligibilityPolicy', () {
    test(
      'eligibleFriends returns only accepted friends not already in circle',
      () {
        final result = policy.eligibleFriends(
          snapshot: snapshot,
          existingMemberIds: const {'alice'},
        );
        expect(result, [bob]);
      },
    );

    test('only owner/admin can add accepted friends', () {
      expect(
        policy.canAddToCircle(
          snapshot: snapshot,
          candidateUserId: 'alice',
          callerRole: CircleRole.owner,
        ),
        isTrue,
      );
      expect(
        policy.canAddToCircle(
          snapshot: snapshot,
          candidateUserId: 'alice',
          callerRole: CircleRole.admin,
        ),
        isTrue,
      );
      expect(
        policy.canAddToCircle(
          snapshot: snapshot,
          candidateUserId: 'alice',
          callerRole: CircleRole.member,
        ),
        isFalse,
      );
      expect(
        policy.canAddToCircle(
          snapshot: snapshot,
          candidateUserId: 'stranger',
          callerRole: CircleRole.owner,
        ),
        isFalse,
      );
      expect(
        policy.canAddToCircle(
          snapshot: snapshot,
          candidateUserId: 'pending',
          callerRole: CircleRole.admin,
        ),
        isFalse,
      );
    });

    test('only owner/admin can remove others; any member can leave self', () {
      expect(
        policy.canRemoveMember(
          callerId: 'u1',
          callerRole: CircleRole.member,
          targetUserId: 'u2',
        ),
        isFalse,
      );
      expect(
        policy.canRemoveMember(
          callerId: 'u1',
          callerRole: CircleRole.member,
          targetUserId: 'u1',
        ),
        isTrue,
      );
      expect(
        policy.canRemoveMember(
          callerId: 'u1',
          callerRole: CircleRole.owner,
          targetUserId: 'u2',
        ),
        isTrue,
      );
    });
  });
}
