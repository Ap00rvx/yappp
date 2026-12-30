import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../domain/entities/friend_snapshot.dart';
import '../../domain/repositories/friends_repository.dart';

sealed class ContactsEvent extends Equatable {
  const ContactsEvent();
  @override
  List<Object?> get props => const [];
}

final class ContactsSearchRequested extends ContactsEvent {
  const ContactsSearchRequested({
    required this.query,
    required this.excludeUserId,
  });

  final String query;
  final String excludeUserId;

  @override
  List<Object?> get props => [query, excludeUserId];
}

final class FriendRequestSent extends ContactsEvent {
  const FriendRequestSent({
    required this.currentUserId,
    required this.targetUserId,
  });

  final String currentUserId;
  final String targetUserId;

  @override
  List<Object?> get props => [currentUserId, targetUserId];
}

final class FriendRequestAccepted extends ContactsEvent {
  const FriendRequestAccepted({
    required this.currentUserId,
    required this.requesterId,
  });

  final String currentUserId;
  final String requesterId;

  @override
  List<Object?> get props => [currentUserId, requesterId];
}

final class FriendRequestRemoved extends ContactsEvent {
  const FriendRequestRemoved({
    required this.currentUserId,
    required this.otherUserId,
  });

  final String currentUserId;
  final String otherUserId;

  @override
  List<Object?> get props => [currentUserId, otherUserId];
}

sealed class ContactsState extends Equatable {
  const ContactsState();
  @override
  List<Object?> get props => const [];
}

final class ContactsInitial extends ContactsState {
  const ContactsInitial();
}

final class ContactsLoading extends ContactsState {
  const ContactsLoading();
}

final class ContactsLoaded extends ContactsState {
  const ContactsLoaded(this.profiles, {this.snapshot = const FriendSnapshot()});

  final List<UserProfile> profiles;
  final FriendSnapshot snapshot;

  @override
  List<Object?> get props => [profiles, snapshot];
}

final class ContactsFailureState extends ContactsState {
  const ContactsFailureState(this.failure);
  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}

final class ContactsBloc extends Bloc<ContactsEvent, ContactsState> {
  ContactsBloc({
    required ProfileRepository profileRepository,
    required FriendsRepository friendsRepository,
  }) : _profileRepository = profileRepository,
       _friendsRepository = friendsRepository,
       super(const ContactsInitial()) {
    on<ContactsSearchRequested>(_onSearch, transformer: restartable());
    on<FriendRequestSent>(_onSendRequest, transformer: droppable());
    on<FriendRequestAccepted>(_onAcceptRequest, transformer: droppable());
    on<FriendRequestRemoved>(_onRemoveRequest, transformer: droppable());
  }

  final ProfileRepository _profileRepository;
  final FriendsRepository _friendsRepository;
  String _lastQuery = '';

  Future<void> _onSearch(
    ContactsSearchRequested event,
    Emitter<ContactsState> emit,
  ) async {
    _lastQuery = event.query;
    if (state is! ContactsLoaded) {
      emit(const ContactsLoading());
    }

    final profilesResult = await _profileRepository.searchProfiles(
      query: event.query,
      excludeUserId: event.excludeUserId,
    );
    final snapshotResult = await _friendsRepository.fetchSnapshot(
      event.excludeUserId,
    );

    switch (profilesResult) {
      case RequestSuccess(:final data):
        final snapshot = snapshotResult is RequestSuccess<FriendSnapshot>
            ? snapshotResult.data
            : (state is ContactsLoaded
                  ? (state as ContactsLoaded).snapshot
                  : const FriendSnapshot());
        emit(ContactsLoaded(data, snapshot: snapshot));
      case RequestFailure(:final failure):
        emit(ContactsFailureState(failure));
      case RequestCancelled():
        break;
    }
  }

  Future<void> _onSendRequest(
    FriendRequestSent event,
    Emitter<ContactsState> emit,
  ) async {
    final result = await _friendsRepository.sendRequest(
      currentUserId: event.currentUserId,
      targetUserId: event.targetUserId,
    );
    if (result is RequestFailure<void>) {
      emit(ContactsFailureState(result.failure));
      return;
    }
    add(
      ContactsSearchRequested(
        query: _lastQuery,
        excludeUserId: event.currentUserId,
      ),
    );
  }

  Future<void> _onAcceptRequest(
    FriendRequestAccepted event,
    Emitter<ContactsState> emit,
  ) async {
    final result = await _friendsRepository.acceptRequest(
      requesterId: event.requesterId,
    );
    if (result is RequestFailure<void>) {
      emit(ContactsFailureState(result.failure));
      return;
    }
    add(
      ContactsSearchRequested(
        query: _lastQuery,
        excludeUserId: event.currentUserId,
      ),
    );
  }

  Future<void> _onRemoveRequest(
    FriendRequestRemoved event,
    Emitter<ContactsState> emit,
  ) async {
    final result = await _friendsRepository.removeOrCancel(
      currentUserId: event.currentUserId,
      otherUserId: event.otherUserId,
    );
    if (result is RequestFailure<void>) {
      emit(ContactsFailureState(result.failure));
      return;
    }
    add(
      ContactsSearchRequested(
        query: _lastQuery,
        excludeUserId: event.currentUserId,
      ),
    );
  }
}
