import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../shared/enums/message_status.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/messaging_repository.dart';

sealed class MessagingEvent extends Equatable {
  const MessagingEvent();
  @override
  List<Object?> get props => const [];
}

final class MessagesLoadRequested extends MessagingEvent {
  const MessagesLoadRequested({this.loadMore = false});
  final bool loadMore;

  @override
  List<Object?> get props => [loadMore];
}

final class MessageSendRequested extends MessagingEvent {
  const MessageSendRequested(this.body);
  final String body;

  @override
  List<Object?> get props => [body];
}

final class MessageRetryRequested extends MessagingEvent {
  const MessageRetryRequested(this.clientMessageId);
  final String clientMessageId;

  @override
  List<Object?> get props => [clientMessageId];
}

final class MessageReactionToggled extends MessagingEvent {
  const MessageReactionToggled({required this.messageId, required this.emoji});

  final String messageId;
  final String emoji;

  @override
  List<Object?> get props => [messageId, emoji];
}

final class MessagingState extends Equatable {
  const MessagingState({
    this.messages = const <Message>[],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.nextCursor,
    this.failure,
  });

  /// Ordered newest-first for reversed chat `ListView`.
  final List<Message> messages;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? nextCursor;
  final AppFailure? failure;

  MessagingState copyWith({
    List<Message>? messages,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? nextCursor,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return MessagingState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      nextCursor: nextCursor ?? this.nextCursor,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [
    messages,
    isLoading,
    isLoadingMore,
    hasMore,
    nextCursor,
    failure,
  ];
}

/// Per-conversation BLoC with optimistic sending, `sequential()` write order,
/// idempotent retries, and reaction toggles.
final class MessagingBloc extends Bloc<MessagingEvent, MessagingState> {
  MessagingBloc({
    required MessagingRepository repository,
    required String conversationId,
    required String currentUserId,
    required IdGenerator idGenerator,
    Clock clock = const SystemClock(),
  }) : _repository = repository,
       _conversationId = conversationId,
       _currentUserId = currentUserId,
       _idGenerator = idGenerator,
       _clock = clock,
       super(const MessagingState()) {
    on<MessagesLoadRequested>(_onLoad, transformer: restartable());
    on<MessageSendRequested>(_onSend, transformer: sequential());
    on<MessageRetryRequested>(_onRetry, transformer: sequential());
    on<MessageReactionToggled>(_onToggleReaction, transformer: sequential());
  }

  final MessagingRepository _repository;
  final String _conversationId;
  final String _currentUserId;
  final IdGenerator _idGenerator;
  final Clock _clock;

  Future<void> _onLoad(
    MessagesLoadRequested event,
    Emitter<MessagingState> emit,
  ) async {
    if (event.loadMore && (!state.hasMore || state.isLoadingMore)) return;

    emit(
      event.loadMore
          ? state.copyWith(isLoadingMore: true, clearFailure: true)
          : state.copyWith(isLoading: true, clearFailure: true),
    );

    final result = await _repository.fetchMessages(
      conversationId: _conversationId,
      currentUserId: _currentUserId,
      beforeIso: event.loadMore ? state.nextCursor : null,
    );

    switch (result) {
      case RequestSuccess(:final data):
        final merged = event.loadMore
            ? [...state.messages, ...data.items]
            : data.items;
        emit(
          state.copyWith(
            messages: merged,
            isLoading: false,
            isLoadingMore: false,
            hasMore: data.hasMore,
            nextCursor: data.nextCursor,
          ),
        );
      case RequestFailure(:final failure):
        emit(
          state.copyWith(
            isLoading: false,
            isLoadingMore: false,
            failure: failure,
          ),
        );
      case RequestCancelled():
        emit(state.copyWith(isLoading: false, isLoadingMore: false));
    }
  }

  Future<void> _onSend(
    MessageSendRequested event,
    Emitter<MessagingState> emit,
  ) async {
    final text = event.body.trim();
    if (text.isEmpty) return;

    final clientId = _idGenerator.nextId();
    final optimistic = Message(
      id: clientId,
      clientMessageId: clientId,
      conversationId: _conversationId,
      senderId: _currentUserId,
      body: text,
      createdAt: _clock.now(),
      status: MessageStatus.sending,
    );

    emit(
      state.copyWith(
        messages: [optimistic, ...state.messages],
        clearFailure: true,
      ),
    );

    await _dispatchSend(optimistic, emit);
  }

  Future<void> _onRetry(
    MessageRetryRequested event,
    Emitter<MessagingState> emit,
  ) async {
    final idx = state.messages.indexWhere(
      (m) => m.clientMessageId == event.clientMessageId,
    );
    if (idx == -1) return;

    final retrying = state.messages[idx].copyWith(
      status: MessageStatus.sending,
    );
    final list = List<Message>.of(state.messages)..[idx] = retrying;
    emit(state.copyWith(messages: list, clearFailure: true));

    await _dispatchSend(retrying, emit);
  }

  Future<void> _dispatchSend(
    Message optimistic,
    Emitter<MessagingState> emit,
  ) async {
    final result = await _repository.sendTextMessage(
      conversationId: _conversationId,
      senderId: _currentUserId,
      clientMessageId: optimistic.clientMessageId,
      body: optimistic.body,
    );

    final idx = state.messages.indexWhere(
      (m) => m.clientMessageId == optimistic.clientMessageId,
    );
    if (idx == -1) return;

    final updated = List<Message>.of(state.messages);
    switch (result) {
      case RequestSuccess(:final data):
        updated[idx] = data.copyWith(status: MessageStatus.sent);
        emit(state.copyWith(messages: updated));
      case RequestFailure(:final failure):
        updated[idx] = updated[idx].copyWith(status: MessageStatus.failed);
        emit(state.copyWith(messages: updated, failure: failure));
      case RequestCancelled():
        updated[idx] = updated[idx].copyWith(status: MessageStatus.failed);
        emit(state.copyWith(messages: updated));
    }
  }

  Future<void> _onToggleReaction(
    MessageReactionToggled event,
    Emitter<MessagingState> emit,
  ) async {
    final idx = state.messages.indexWhere((m) => m.id == event.messageId);
    if (idx == -1) return;

    final original = state.messages[idx];
    final isAdding = !original.myReactions.contains(event.emoji);
    final nextCounts = Map<String, int>.of(original.reactions);
    final nextMine = Set<String>.of(original.myReactions);

    if (isAdding) {
      nextCounts[event.emoji] = (nextCounts[event.emoji] ?? 0) + 1;
      nextMine.add(event.emoji);
    } else {
      final count = (nextCounts[event.emoji] ?? 1) - 1;
      if (count <= 0) {
        nextCounts.remove(event.emoji);
      } else {
        nextCounts[event.emoji] = count;
      }
      nextMine.remove(event.emoji);
    }

    final list = List<Message>.of(state.messages)
      ..[idx] = original.copyWith(reactions: nextCounts, myReactions: nextMine);
    emit(state.copyWith(messages: list));

    final result = await _repository.toggleReaction(
      conversationId: _conversationId,
      messageId: event.messageId,
      userId: _currentUserId,
      emoji: event.emoji,
      add: isAdding,
    );

    if (result is RequestFailure<void>) {
      // Revert optimistic reaction on failure.
      final revertList = List<Message>.of(state.messages)..[idx] = original;
      emit(state.copyWith(messages: revertList, failure: result.failure));
    }
  }
}
