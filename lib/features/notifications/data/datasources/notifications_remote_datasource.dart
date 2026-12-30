import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../domain/entities/app_notification.dart';
import '../models/notification_dto.dart';

final class NotificationsRemoteDataSource {
  const NotificationsRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  Future<RequestResult<List<AppNotification>>> fetchNotifications(
    String userId,
  ) {
    return _dbAdapter.run<List<AppNotification>>(
      metadata: RequestMetadata(
        operationName: 'notifications.list',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'notifications.list:$userId',
        featureTag: 'notifications',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final rows = await client
            .from(SupabaseTables.notifications)
            .select()
            .eq('recipient_id', userId)
            .order('created_at', ascending: false)
            .limit(40);
        return rows.map(NotificationDto.fromJson).toList(growable: false);
      },
    );
  }

  Future<RequestResult<void>> markRead(String notificationId) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'notifications.markRead',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'notifications',
        isMutation: true,
      ),
      operation: (client) async {
        await client
            .from(SupabaseTables.notifications)
            .update({'read_at': DateTime.now().toUtc().toIso8601String()})
            .eq('id', notificationId);
      },
    );
  }

  Future<RequestResult<void>> markAllRead(String userId) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'notifications.markAllRead',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'notifications',
        isMutation: true,
      ),
      operation: (client) async {
        await client
            .from(SupabaseTables.notifications)
            .update({'read_at': DateTime.now().toUtc().toIso8601String()})
            .eq('recipient_id', userId)
            .isFilter('read_at', null);
      },
    );
  }
}
