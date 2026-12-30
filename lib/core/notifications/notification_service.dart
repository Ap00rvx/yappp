import '../networking/adapters/supabase_adapters.dart';
import '../networking/request_manager/request_models.dart';
import '../networking/request_manager/request_result.dart';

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

/// Registers and removes FCM device tokens in Supabase via `RequestManager`.
abstract interface class DeviceTokenRegistrar {
  Future<RequestResult<void>> registerToken({
    required String token,
    String platform = 'android',
    String? deviceName,
  });

  Future<RequestResult<void>> removeToken(String token);
}

final class SupabaseDeviceTokenRegistrar implements DeviceTokenRegistrar {
  const SupabaseDeviceTokenRegistrar({required SupabaseDbAdapter dbAdapter})
    : _dbAdapter = dbAdapter;

  final SupabaseDbAdapter _dbAdapter;

  @override
  Future<RequestResult<void>> registerToken({
    required String token,
    String platform = 'android',
    String? deviceName,
  }) => _dbAdapter.run<void>(
    metadata: const RequestMetadata(
      operationName: 'devices.upsert',
      operationType: RequestOperationType.supabaseDb,
      featureTag: 'notifications',
      isMutation: true,
    ),
    config: const RequestConfig(priority: RequestPriority.low),
    operation: (client) async {
      await client.rpc<void>(
        'upsert_user_device',
        params: {
          'p_push_token': token,
          'p_platform': platform,
          'p_device_name': deviceName,
        },
      );
    },
  );

  @override
  Future<RequestResult<void>> removeToken(String token) => _dbAdapter.run<void>(
    metadata: const RequestMetadata(
      operationName: 'devices.remove',
      operationType: RequestOperationType.supabaseDb,
      featureTag: 'notifications',
      isMutation: true,
    ),
    config: const RequestConfig(priority: RequestPriority.low),
    operation: (client) async {
      await client.rpc<void>(
        'remove_user_device',
        params: {'p_push_token': token},
      );
    },
  );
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
