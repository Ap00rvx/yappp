import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

sealed class ProfileEvent extends Equatable {
  const ProfileEvent();
  @override
  List<Object?> get props => const [];
}

final class ProfileLoadRequested extends ProfileEvent {
  const ProfileLoadRequested(this.userId);
  final String userId;

  @override
  List<Object?> get props => [userId];
}

final class ProfileUpdateRequested extends ProfileEvent {
  const ProfileUpdateRequested({
    required this.userId,
    required this.displayName,
    this.username,
    this.bio = '',
    this.avatarUrl,
  });

  final String userId;
  final String displayName;
  final String? username;
  final String bio;
  final String? avatarUrl;

  @override
  List<Object?> get props => [userId, displayName, username, bio, avatarUrl];
}

sealed class ProfileState extends Equatable {
  const ProfileState();
  @override
  List<Object?> get props => const [];
}

final class ProfileInitial extends ProfileState {
  const ProfileInitial();
}

final class ProfileLoading extends ProfileState {
  const ProfileLoading();
}

final class ProfileLoaded extends ProfileState {
  const ProfileLoaded(
    this.profile, {
    this.isSaving = false,
    this.saved = false,
  });
  final UserProfile profile;
  final bool isSaving;
  final bool saved;

  @override
  List<Object?> get props => [profile, isSaving, saved];
}

final class ProfileFailureState extends ProfileState {
  const ProfileFailureState(this.failure);
  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}

final class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({required ProfileRepository repository})
    : _repository = repository,
      super(const ProfileInitial()) {
    on<ProfileLoadRequested>(_onLoad, transformer: restartable());
    on<ProfileUpdateRequested>(_onUpdate, transformer: droppable());
  }

  final ProfileRepository _repository;

  Future<void> _onLoad(
    ProfileLoadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(const ProfileLoading());
    final result = await _repository.fetchMyProfile(event.userId);
    switch (result) {
      case RequestSuccess(:final data):
        emit(ProfileLoaded(data));
      case RequestFailure(:final failure):
        emit(ProfileFailureState(failure));
      case RequestCancelled():
        break;
    }
  }

  Future<void> _onUpdate(
    ProfileUpdateRequested event,
    Emitter<ProfileState> emit,
  ) async {
    final current = state;
    if (current is ProfileLoaded) {
      emit(ProfileLoaded(current.profile, isSaving: true));
    } else {
      emit(const ProfileLoading());
    }

    final result = await _repository.updateMyProfile(
      userId: event.userId,
      displayName: event.displayName,
      username: event.username,
      bio: event.bio,
      avatarUrl: event.avatarUrl,
    );
    switch (result) {
      case RequestSuccess(:final data):
        emit(ProfileLoaded(data, saved: true));
      case RequestFailure(:final failure):
        emit(ProfileFailureState(failure));
      case RequestCancelled():
        break;
    }
  }
}
