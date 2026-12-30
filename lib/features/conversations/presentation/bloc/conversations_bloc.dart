import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/conversations_repository.dart';

sealed class ConversationsEvent extends Equatable {
  const ConversationsEvent();
  @override
  List<Object?> get props => const [];
}

final class ConversationsLoadRequested extends ConversationsEvent {
  const ConversationsLoadRequested(this.userId);
  final String userId;

  @override
  List<Object?> get props => [userId];
}

final class DirectConversationRequested extends ConversationsEvent {
  const DirectConversationRequested({
    required this.currentUserId,
    required this.otherUserId,
  });

  final String currentUserId;
  final String otherUserId;

  @override
  List<Object?> get props => [currentUserId, otherUserId];
}

sealed class ConversationsState extends Equatable {
  const ConversationsState();
  @override
  List<Object?> get props => const [];
}

final class ConversationsInitial extends ConversationsState {
  const ConversationsInitial();
}

final class ConversationsLoading extends ConversationsState {
  const ConversationsLoading();
}

final class ConversationsLoaded extends ConversationsState {
  const ConversationsLoaded(this.conversations, {this.openedConversation});

  final List<Conversation> conversations;
  final Conversation? openedConversation;

  @override
  List<Object?> get props => [conversations, openedConversation];
}

final class ConversationsFailureState extends ConversationsState {
  const ConversationsFailureState(this.failure);
  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}

final class ConversationsBloc
    extends Bloc<ConversationsEvent, ConversationsState> {
  ConversationsBloc({required ConversationsRepository repository})
    : _repository = repository,
      super(const ConversationsInitial()) {
    on<ConversationsLoadRequested>(_onLoad, transformer: restartable());
    on<DirectConversationRequested>(_onCreateDirect, transformer: droppable());
  }

  final ConversationsRepository _repository;

  Future<void> _onLoad(
    ConversationsLoadRequested event,
    Emitter<ConversationsState> emit,
  ) async {
    emit(const ConversationsLoading());
    final result = await _repository.fetchConversations(event.userId);
    switch (result) {
      case RequestSuccess(:final data):
        emit(ConversationsLoaded(data));
      case RequestFailure(:final failure):
        emit(ConversationsFailureState(failure));
      case RequestCancelled():
        break;
    }
  }

  Future<void> _onCreateDirect(
    DirectConversationRequested event,
    Emitter<ConversationsState> emit,
  ) async {
    final existing = state is ConversationsLoaded
        ? (state as ConversationsLoaded).conversations
        : const <Conversation>[];

    final result = await _repository.getOrCreateDirectConversation(
      currentUserId: event.currentUserId,
      otherUserId: event.otherUserId,
    );
    switch (result) {
      case RequestSuccess(:final data):
        final updated = [data, ...existing.where((c) => c.id != data.id)];
        emit(ConversationsLoaded(updated, openedConversation: data));
      case RequestFailure(:final failure):
        emit(ConversationsFailureState(failure));
      case RequestCancelled():
        break;
    }
  }
}
