import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/features/contacts/domain/entities/friend_snapshot.dart';
import 'package:yappp/features/contacts/domain/repositories/friends_repository.dart';
import 'package:yappp/features/contacts/presentation/bloc/contacts_bloc.dart';
import 'package:yappp/features/profile/domain/entities/user_profile.dart';
import 'package:yappp/features/profile/domain/repositories/profile_repository.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockFriendsRepository extends Mock implements FriendsRepository {}

void main() {
  const peer = UserProfile(id: 'u2', displayName: 'Mira', username: 'mira');
  late _MockProfileRepository profileRepo;
  late _MockFriendsRepository friendsRepo;

  setUp(() {
    profileRepo = _MockProfileRepository();
    friendsRepo = _MockFriendsRepository();
  });

  blocTest<ContactsBloc, ContactsState>(
    'loads profiles alongside friend request snapshot',
    build: () {
      when(
        () => profileRepo.searchProfiles(query: '', excludeUserId: 'u1'),
      ).thenAnswer(
        (_) async => const RequestSuccess<List<UserProfile>>(
          data: [peer],
          requestId: 'r1',
          duration: Duration.zero,
        ),
      );
      when(() => friendsRepo.fetchSnapshot('u1')).thenAnswer(
        (_) async => const RequestSuccess<FriendSnapshot>(
          data: FriendSnapshot(
            incomingRequests: [peer],
            statusByUserId: {'u2': FriendshipStatus.incomingPending},
          ),
          requestId: 'r2',
          duration: Duration.zero,
        ),
      );
      return ContactsBloc(
        profileRepository: profileRepo,
        friendsRepository: friendsRepo,
      );
    },
    act: (bloc) =>
        bloc.add(const ContactsSearchRequested(query: '', excludeUserId: 'u1')),
    expect: () => const [
      ContactsLoading(),
      ContactsLoaded(
        [peer],
        snapshot: FriendSnapshot(
          incomingRequests: [peer],
          statusByUserId: {'u2': FriendshipStatus.incomingPending},
        ),
      ),
    ],
  );

  blocTest<ContactsBloc, ContactsState>(
    'sends friend request and refreshes snapshot',
    build: () {
      when(
        () => friendsRepo.sendRequest(currentUserId: 'u1', targetUserId: 'u2'),
      ).thenAnswer(
        (_) async => const RequestSuccess<void>(
          data: null,
          requestId: 'r3',
          duration: Duration.zero,
        ),
      );
      when(
        () => profileRepo.searchProfiles(query: '', excludeUserId: 'u1'),
      ).thenAnswer(
        (_) async => const RequestSuccess<List<UserProfile>>(
          data: [peer],
          requestId: 'r4',
          duration: Duration.zero,
        ),
      );
      when(() => friendsRepo.fetchSnapshot('u1')).thenAnswer(
        (_) async => const RequestSuccess<FriendSnapshot>(
          data: FriendSnapshot(
            statusByUserId: {'u2': FriendshipStatus.outgoingPending},
          ),
          requestId: 'r5',
          duration: Duration.zero,
        ),
      );
      return ContactsBloc(
        profileRepository: profileRepo,
        friendsRepository: friendsRepo,
      );
    },
    act: (bloc) => bloc.add(
      const FriendRequestSent(currentUserId: 'u1', targetUserId: 'u2'),
    ),
    expect: () => const [
      ContactsLoading(),
      ContactsLoaded(
        [peer],
        snapshot: FriendSnapshot(
          statusByUserId: {'u2': FriendshipStatus.outgoingPending},
        ),
      ),
    ],
  );
}
