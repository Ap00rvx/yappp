import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_datasource.dart';

final class NotificationsRepositoryImpl implements NotificationsRepository {
  const NotificationsRepositoryImpl(this._remote);

  final NotificationsRemoteDataSource _remote;

  @override
  Future<RequestResult<List<AppNotification>>> fetchNotifications(
    String userId,
  ) => _remote.fetchNotifications(userId);

  @override
  Future<RequestResult<void>> markRead(String notificationId) =>
      _remote.markRead(notificationId);

  @override
  Future<RequestResult<void>> markAllRead(String userId) =>
      _remote.markAllRead(userId);
}
