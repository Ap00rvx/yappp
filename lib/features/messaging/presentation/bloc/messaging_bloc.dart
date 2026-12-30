import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/realtime/realtime_events.dart';
import '../../../../core/realtime/realtime_manager.dart';
import '../../../../core/sync/conflict_resolver.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../shared/enums/message_status.dart';
import '../../data/models/message_dto.dart';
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
  const MessageSendRequested(
    this.body, {
    this.clientMessageId,
    this.type = 'text',
    this.metadata = const <String, Object?>{},
  });

  final String body;
  final String? clientMessageId;
  final String type;
  final Map<String, Object?> metadata;

  @override
  List<Object?> get props => [body, clientMessageId, type, metadata];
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

final class MessageEditRequested extends MessagingEvent {
  const MessageEditRequested({required this.messageId, required this.body});

  final String messageId;
  final String body;

  @override
  List<Object?> get props => [messageId, body];
}

final class MessageDeleteRequested extends MessagingEvent {
  const MessageDeleteRequested(this.messageId);
  final String messageId;

  @override
  List<Object?> get props => [messageId];
}

final class MessagingTypingChanged extends MessagingEvent {
  const MessagingTypingChanged(this.isTyping);
  final bool isTyping;

  @override
  List<Object?> get props => [isTyping];
}

final class _RealtimeEventReceived extends MessagingEvent {
  const _RealtimeEventReceived(this.event);
  final RealtimeEvent event;

  @override
  List<Object?> get props => [event];
}

final class MessagingState extends Equatable {
  const MessagingState({
    this.messages = const <Message>[],
    this.typingUserIds = const <String>{},
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.nextCursor,
    this.failure,
  });

  /// Ordered newest-first for reversed chat `ListView`.
  final List<Message> messages;
  final Set<String> typingUserIds;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? nextCursor;
  final AppFailure? failure;

  bool get someoneIsTyping => typingUserIds.isNotEmpty;

  MessagingState copyWith({
    List<Message>? messages,
    Set<String>? typingUserIds,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? nextCursor,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return MessagingState(
      messages: messages ?? this.messages,
      typingUserIds: typingUserIds ?? this.typingUserIds,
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
    typingUserIds,
    isLoading,
    isLoadingMore,
    hasMore,
    nextCursor,
    failure,
  ];
}

/// Per-conversation BLoC with optimistic sending, `sequential()` write order,
/// idempotent retries, reaction toggles, and ref-counted Realtime updates.
final class MessagingBloc extends Bloc<MessagingEvent, MessagingState> {
  MessagingBloc({
    required MessagingRepository repository,
    required String conversationId,
    required String currentUserId,
    required IdGenerator idGenerator,
    Clock clock = const SystemClock(),
    RealtimeManager realtimeManager = const NoOpRealtimeManager(),
    ConflictResolver conflictResolver = const ConflictResolver(),
  }) : _repository = repository,
       _conversationId = conversationId,
       _currentUserId = currentUserId,
       _idGenerator = idGenerator,
       _clock = clock,
       _realtimeManager = realtimeManager,
       _conflictResolver = conflictResolver,
       super(const MessagingState()) {
    on<MessagesLoadRequested>(_onLoad, transformer: restartable());
    on<MessageSendRequested>(_onSend, transformer: sequential());
    on<MessageRetryRequested>(_onRetry, transformer: sequential());
    on<MessageReactionToggled>(_onToggleReaction, transformer: sequential());
    on<MessageEditRequested>(_onEdit, transformer: sequential());
    on<MessageDeleteRequested>(_onDelete, transformer: sequential());
    on<MessagingTypingChanged>(_onLocalTypingChanged);
    on<_RealtimeEventReceived>(_onRealtimeEvent);

    _realtimeSub = _realtimeManager
        .watchConversation(_conversationId)
        .listen((event) => add(_RealtimeEventReceived(event)));
  }

  final MessagingRepository _repository;
  final String _conversationId;
  final String _currentUserId;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final RealtimeManager _realtimeManager;
  final ConflictResolver _conflictResolver;

  StreamSubscription<RealtimeEvent>? _realtimeSub;
  final Map<String, Timer> _typingExpiryTimers = <String, Timer>{};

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

    unawaited(
      _realtimeManager.sendTyping(
        conversationId: _conversationId,
        userId: _currentUserId,
        isTyping: false,
      ),
    );

    final clientId = event.clientMessageId ?? _idGenerator.nextId();
    final optimistic = Message(
      id: clientId,
      clientMessageId: clientId,
      conversationId: _conversationId,
      senderId: _currentUserId,
      body: text,
      type: event.type,
      metadata: event.metadata,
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
      type: optimistic.type,
      metadata: optimistic.metadata,
    );

    final idx = state.messages.indexWhere(
      (m) => m.clientMessageId == optimistic.clientMessageId,
    );
    if (idx == -1) return;

    final updated = List<Message>.of(state.messages);
    switch (result) {
      case RequestSuccess(:final data):
        updated[idx] = _conflictResolver.resolveMessage(
          local: updated[idx],
          incoming: data.copyWith(status: MessageStatus.sent),
        );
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
      final revertList = List<Message>.of(state.messages)..[idx] = original;
      emit(state.copyWith(messages: revertList, failure: result.failure));
    }
  }

  Future<void> _onEdit(
    MessageEditRequested event,
    Emitter<MessagingState> emit,
  ) async {
    final text = event.body.trim();
    if (text.isEmpty) return;

    final idx = state.messages.indexWhere((m) => m.id == event.messageId);
    if (idx == -1) return;

    final original = state.messages[idx];
    final list = List<Message>.of(state.messages)
      ..[idx] = original.copyWith(body: text, editedAt: _clock.now());
    emit(state.copyWith(messages: list, clearFailure: true));

    final result = await _repository.editMessage(
      messageId: event.messageId,
      body: text,
    );
    switch (result) {
      case RequestSuccess(:final data):
        final merged = List<Message>.of(state.messages);
        final currentIdx = merged.indexWhere((m) => m.id == data.id);
        if (currentIdx != -1) {
          merged[currentIdx] = _conflictResolver.resolveMessage(
            local: merged[currentIdx],
            incoming: data,
          );
        }
        emit(state.copyWith(messages: merged));
      case RequestFailure(:final failure):
        final revert = List<Message>.of(state.messages);
        final currentIdx = revert.indexWhere((m) => m.id == original.id);
        if (currentIdx != -1) revert[currentIdx] = original;
        emit(state.copyWith(messages: revert, failure: failure));
      case RequestCancelled():
        break;
    }
  }

  Future<void> _onDelete(
    MessageDeleteRequested event,
    Emitter<MessagingState> emit,
  ) async {
    final idx = state.messages.indexWhere((m) => m.id == event.messageId);
    if (idx == -1) return;

    final original = state.messages[idx];
    final list = List<Message>.of(state.messages)
      ..[idx] = original.copyWith(body: '', deletedAt: _clock.now());
    emit(state.copyWith(messages: list, clearFailure: true));

    final result = await _repository.deleteMessage(event.messageId);
    if (result is RequestFailure<void>) {
      final revert = List<Message>.of(state.messages);
      final currentIdx = revert.indexWhere((m) => m.id == original.id);
      if (currentIdx != -1) revert[currentIdx] = original;
      emit(state.copyWith(messages: revert, failure: result.failure));
    }
  }

  Future<void> _onLocalTypingChanged(
    MessagingTypingChanged event,
    Emitter<MessagingState> emit,
  ) async {
    await _realtimeManager.sendTyping(
      conversationId: _conversationId,
      userId: _currentUserId,
      isTyping: event.isTyping,
    );
  }

  void _onRealtimeEvent(
    _RealtimeEventReceived wrapper,
    Emitter<MessagingState> emit,
  ) {
    switch (wrapper.event) {
      case RealtimeMessageEvent(:final payload):
        final incoming = MessageDto.fromJson(payload);
        final idx = state.messages.indexWhere(
          (m) =>
              m.id == incoming.id ||
              m.clientMessageId == incoming.clientMessageId,
        );
        final list = List<Message>.of(state.messages);
        if (idx == -1) {
          list.insert(0, incoming);
        } else {
          list[idx] = _conflictResolver.resolveMessage(
            local: list[idx],
            incoming: incoming,
          );
        }
        emit(state.copyWith(messages: list));
      case RealtimeTypingEvent(:final userId, :final isTyping):
        if (userId == _currentUserId) return;
        _typingExpiryTimers.remove(userId)?.cancel();
        final next = Set<String>.of(state.typingUserIds);
        if (isTyping) {
          next.add(userId);
          _typingExpiryTimers[userId] = Timer(const Duration(seconds: 4), () {
            if (!isClosed) {
              add(
                _RealtimeEventReceived(
                  RealtimeTypingEvent(
                    conversationId: _conversationId,
                    userId: userId,
                    isTyping: false,
                  ),
                ),
              );
            }
          });
        } else {
          next.remove(userId);
        }
        emit(state.copyWith(typingUserIds: next));
      case RealtimeReconnectedEvent():
        // Catch up any messages missed during the socket drop.
        add(const MessagesLoadRequested());
      case RealtimeReadReceiptEvent():
        break;
    }
  }

  @override
  Future<void> close() async {
    for (final timer in _typingExpiryTimers.values) {
      timer.cancel();
    }
    _typingExpiryTimers.clear();
    await _realtimeSub?.cancel();
    await _realtimeManager.releaseConversation(_conversationId);
    return super.close();
  }
}
