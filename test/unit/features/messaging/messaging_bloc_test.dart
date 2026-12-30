import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/core/utils/clock.dart';
import 'package:yappp/core/utils/id_generator.dart';
import 'package:yappp/features/messaging/domain/entities/message.dart';
import 'package:yappp/features/messaging/domain/repositories/messaging_repository.dart';
import 'package:yappp/features/messaging/presentation/bloc/messaging_bloc.dart';
import 'package:yappp/shared/enums/message_status.dart';
import 'package:yappp/shared/models/paginated_result.dart';

class _MockMessagingRepository extends Mock implements MessagingRepository {}

class _FixedIdGenerator implements IdGenerator {
  @override
  String nextId() => 'client-msg-1';
}

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 30, 12);
}

void main() {
  late _MockMessagingRepository repository;
  final now = DateTime.utc(2026, 12, 30, 12);

  setUp(() {
    repository = _MockMessagingRepository();
  });

  blocTest<MessagingBloc, MessagingState>(
    'loads messages and keeps pagination cursor',
    build: () {
      final serverMsg = Message(
        id: 'srv-1',
        clientMessageId: 'cli-1',
        conversationId: 'conv-1',
        senderId: 'user-2',
        body: 'Hey there',
        createdAt: now,
      );
      when(
        () => repository.fetchMessages(
          conversationId: 'conv-1',
          currentUserId: 'user-1',
        ),
      ).thenAnswer(
        (_) async => RequestSuccess<PaginatedResult<Message>>(
          data: PaginatedResult<Message>(
            items: [serverMsg],
            hasMore: true,
            nextCursor: now.toIso8601String(),
          ),
          requestId: 'r1',
          duration: Duration.zero,
        ),
      );
      return MessagingBloc(
        repository: repository,
        conversationId: 'conv-1',
        currentUserId: 'user-1',
        idGenerator: _FixedIdGenerator(),
        clock: _FixedClock(),
      );
    },
    act: (bloc) => bloc.add(const MessagesLoadRequested()),
    expect: () => [
      const MessagingState(isLoading: true),
      MessagingState(
        messages: [
          Message(
            id: 'srv-1',
            clientMessageId: 'cli-1',
            conversationId: 'conv-1',
            senderId: 'user-2',
            body: 'Hey there',
            createdAt: now,
          ),
        ],
        hasMore: true,
        nextCursor: now.toIso8601String(),
      ),
    ],
  );

  blocTest<MessagingBloc, MessagingState>(
    'sends optimistically then reconciles with server message',
    build: () {
      final confirmed = Message(
        id: 'srv-99',
        clientMessageId: 'client-msg-1',
        conversationId: 'conv-1',
        senderId: 'user-1',
        body: 'Hello!',
        createdAt: now,
      );
      when(
        () => repository.sendTextMessage(
          conversationId: 'conv-1',
          senderId: 'user-1',
          clientMessageId: 'client-msg-1',
          body: 'Hello!',
        ),
      ).thenAnswer(
        (_) async => RequestSuccess<Message>(
          data: confirmed,
          requestId: 'r2',
          duration: Duration.zero,
        ),
      );
      return MessagingBloc(
        repository: repository,
        conversationId: 'conv-1',
        currentUserId: 'user-1',
        idGenerator: _FixedIdGenerator(),
        clock: _FixedClock(),
      );
    },
    act: (bloc) => bloc.add(const MessageSendRequested('Hello!')),
    expect: () => [
      MessagingState(
        messages: [
          Message(
            id: 'client-msg-1',
            clientMessageId: 'client-msg-1',
            conversationId: 'conv-1',
            senderId: 'user-1',
            body: 'Hello!',
            createdAt: now,
            status: MessageStatus.sending,
          ),
        ],
      ),
      MessagingState(
        messages: [
          Message(
            id: 'srv-99',
            clientMessageId: 'client-msg-1',
            conversationId: 'conv-1',
            senderId: 'user-1',
            body: 'Hello!',
            createdAt: now,
          ),
        ],
      ),
    ],
  );

  blocTest<MessagingBloc, MessagingState>(
    'marks optimistic message failed on network failure',
    build: () {
      when(
        () => repository.sendTextMessage(
          conversationId: 'conv-1',
          senderId: 'user-1',
          clientMessageId: 'client-msg-1',
          body: 'Offline note',
        ),
      ).thenAnswer(
        (_) async => const RequestFailure<Message>(
          failure: NetworkFailure.offline(),
          requestId: 'r3',
          duration: Duration.zero,
          queuedOffline: true,
        ),
      );
      return MessagingBloc(
        repository: repository,
        conversationId: 'conv-1',
        currentUserId: 'user-1',
        idGenerator: _FixedIdGenerator(),
        clock: _FixedClock(),
      );
    },
    act: (bloc) => bloc.add(const MessageSendRequested('Offline note')),
    expect: () => [
      MessagingState(
        messages: [
          Message(
            id: 'client-msg-1',
            clientMessageId: 'client-msg-1',
            conversationId: 'conv-1',
            senderId: 'user-1',
            body: 'Offline note',
            createdAt: now,
            status: MessageStatus.sending,
          ),
        ],
      ),
      MessagingState(
        messages: [
          Message(
            id: 'client-msg-1',
            clientMessageId: 'client-msg-1',
            conversationId: 'conv-1',
            senderId: 'user-1',
            body: 'Offline note',
            createdAt: now,
            status: MessageStatus.failed,
          ),
        ],
        failure: const NetworkFailure.offline(),
      ),
    ],
  );
}
