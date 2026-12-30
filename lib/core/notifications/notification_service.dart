/// Clean abstraction for push & local notifications.
///
/// Swap in a Firebase Messaging + `flutter_local_notifications` implementation
/// once `google-services.json` and FCM secrets are configured.
abstract interface class NotificationService {
  Future<void> initialize();
  Future<bool> requestPermission();
  Future<String?> getPushToken();
  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? conversationId,
  });
}

final class NoOpNotificationService implements NotificationService {
  const NoOpNotificationService();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> getPushToken() async => null;

  @override
  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? conversationId,
  }) async {}
}
