import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/features/notifications/domain/entities/app_notification.dart';
import 'package:yappp/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:yappp/features/notifications/presentation/bloc/notifications_bloc.dart';

class _MockNotificationsRepository extends Mock
    implements NotificationsRepository {}

AppNotification _notif({
  required String id,
  AppNotificationType type = AppNotificationType.contact,
  DateTime? readAt,
}) => AppNotification(
  id: id,
  recipientId: 'u1',
  type: type,
  createdAt: DateTime.utc(2026),
  readAt: readAt,
);

void main() {
  late _MockNotificationsRepository repository;

  setUp(() {
    repository = _MockNotificationsRepository();
  });

  group('NotificationsBloc', () {
    blocTest<NotificationsBloc, NotificationsState>(
      'emits loading then items on successful load',
      build: () {
        when(() => repository.fetchNotifications('u1')).thenAnswer(
          (_) async => RequestSuccess(
            data: [
              _notif(id: 'n1'),
              _notif(id: 'n2', readAt: DateTime.utc(2026)),
            ],
            requestId: 'req-1',
            duration: const Duration(milliseconds: 10),
          ),
        );
        return NotificationsBloc(repository: repository);
      },
      act: (bloc) => bloc.add(const NotificationsLoadRequested('u1')),
      expect: () => [
        const NotificationsState(isLoading: true),
        isA<NotificationsState>()
            .having((s) => s.isLoading, 'isLoading', false)
            .having((s) => s.items.length, 'items.length', 2)
            .having((s) => s.unreadCount, 'unreadCount', 1),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'emits failure when load fails',
      build: () {
        when(() => repository.fetchNotifications('u1')).thenAnswer(
          (_) async => const RequestFailure(
            failure: NetworkFailure.offline(),
            requestId: 'req-1',
            duration: Duration(milliseconds: 10),
          ),
        );
        return NotificationsBloc(repository: repository);
      },
      act: (bloc) => bloc.add(const NotificationsLoadRequested('u1')),
      expect: () => [
        const NotificationsState(isLoading: true),
        isA<NotificationsState>()
            .having((s) => s.isLoading, 'isLoading', false)
            .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
      ],
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'marks a single notification read optimistically',
      seed: () => NotificationsState(
        items: [
          _notif(id: 'n1'),
          _notif(id: 'n2'),
        ],
      ),
      build: () {
        when(() => repository.markRead('n1')).thenAnswer(
          (_) async => const RequestSuccess<void>(
            data: null,
            requestId: 'req-2',
            duration: Duration(milliseconds: 10),
          ),
        );
        return NotificationsBloc(repository: repository);
      },
      act: (bloc) => bloc.add(const NotificationMarkReadRequested('n1')),
      expect: () => [
        isA<NotificationsState>()
            .having((s) => s.items[0].isUnread, 'n1 unread', false)
            .having((s) => s.items[1].isUnread, 'n2 unread', true)
            .having((s) => s.unreadCount, 'unreadCount', 1),
      ],
      verify: (_) {
        verify(() => repository.markRead('n1')).called(1);
      },
    );

    blocTest<NotificationsBloc, NotificationsState>(
      'marks all notifications read optimistically',
      seed: () => NotificationsState(
        items: [
          _notif(id: 'n1'),
          _notif(id: 'n2'),
        ],
      ),
      build: () {
        when(() => repository.markAllRead('u1')).thenAnswer(
          (_) async => const RequestSuccess<void>(
            data: null,
            requestId: 'req-3',
            duration: Duration(milliseconds: 10),
          ),
        );
        return NotificationsBloc(repository: repository);
      },
      act: (bloc) => bloc.add(const NotificationsMarkAllReadRequested('u1')),
      expect: () => [
        isA<NotificationsState>()
            .having((s) => s.unreadCount, 'unreadCount', 0)
            .having((s) => s.hasUnread, 'hasUnread', false),
      ],
      verify: (_) {
        verify(() => repository.markAllRead('u1')).called(1);
      },
    );
  });
}
