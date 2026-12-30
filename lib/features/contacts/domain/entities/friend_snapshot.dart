import 'package:equatable/equatable.dart';

import '../../../profile/domain/entities/user_profile.dart';

enum FriendshipStatus { none, outgoingPending, incomingPending, accepted }

final class FriendSnapshot extends Equatable {
  const FriendSnapshot({
    this.acceptedFriends = const <UserProfile>[],
    this.incomingRequests = const <UserProfile>[],
    this.statusByUserId = const <String, FriendshipStatus>{},
  });

  final List<UserProfile> acceptedFriends;
  final List<UserProfile> incomingRequests;
  final Map<String, FriendshipStatus> statusByUserId;

  FriendshipStatus statusFor(String userId) =>
      statusByUserId[userId] ?? FriendshipStatus.none;

  @override
  List<Object?> get props => [
    acceptedFriends,
    incomingRequests,
    statusByUserId,
  ];
}
