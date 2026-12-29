import '../request_manager/request_models.dart';

/// Persistence hook backed by Drift outbox storage in Phase 4.
abstract interface class QueuePersistence {
  /// Persists an eligible offline mutation identified by [requestId].
  Future<void> persist({
    required String requestId,
    required RequestMetadata metadata,
    required RequestConfig config,
  });
}

/// Default no-op persistence used before Drift outbox is wired in Phase 4.
final class NoOpQueuePersistence implements QueuePersistence {
  const NoOpQueuePersistence();

  @override
  Future<void> persist({
    required String requestId,
    required RequestMetadata metadata,
    required RequestConfig config,
  }) async {}
}
