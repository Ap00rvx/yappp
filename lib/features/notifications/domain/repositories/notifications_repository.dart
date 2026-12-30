import '../../../../core/networking/request_manager/request_result.dart';
import '../entities/app_notification.dart';

abstract interface class NotificationsRepository {
  Future<RequestResult<List<AppNotification>>> fetchNotifications(
    String userId,
  );
  Future<RequestResult<void>> markRead(String notificationId);
  Future<RequestResult<void>> markAllRead(String userId);
}
