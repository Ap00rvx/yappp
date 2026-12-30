import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/domain/repositories/profile_repository.dart';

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
  const ContactsLoaded(this.profiles);
  final List<UserProfile> profiles;

  @override
  List<Object?> get props => [profiles];
}

final class ContactsFailureState extends ContactsState {
  const ContactsFailureState(this.failure);
  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}

final class ContactsBloc extends Bloc<ContactsEvent, ContactsState> {
  ContactsBloc({required ProfileRepository profileRepository})
    : _profileRepository = profileRepository,
      super(const ContactsInitial()) {
    on<ContactsSearchRequested>(_onSearch, transformer: restartable());
  }

  final ProfileRepository _profileRepository;

  Future<void> _onSearch(
    ContactsSearchRequested event,
    Emitter<ContactsState> emit,
  ) async {
    emit(const ContactsLoading());
    final result = await _profileRepository.searchProfiles(
      query: event.query,
      excludeUserId: event.excludeUserId,
    );
    switch (result) {
      case RequestSuccess(:final data):
        emit(ContactsLoaded(data));
      case RequestFailure(:final failure):
        emit(ContactsFailureState(failure));
      case RequestCancelled():
        break;
    }
  }
}
