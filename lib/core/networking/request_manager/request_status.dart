/// Lifecycle states of a request managed by `RequestManager`.
enum RequestStatus {
  created,
  deduplicated,
  persistedOffline,
  queued,
  running,
  retryScheduled,
  authRefreshing,
  succeeded,
  failed,
  cancelled,
}

/// Lightweight lifecycle event emitted for diagnostics and tests.
final class RequestLifecycleEvent {
  const RequestLifecycleEvent({
    required this.requestId,
    required this.operationName,
    required this.status,
    required this.attempt,
    required this.timestamp,
  });

  final String requestId;
  final String operationName;
  final RequestStatus status;
  final int attempt;
  final DateTime timestamp;
}
