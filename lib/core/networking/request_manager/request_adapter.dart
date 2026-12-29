import '../request_queue/queue_diagnostics.dart';
import 'request_cancel_token.dart';
import 'request_models.dart';
import 'request_result.dart';

/// Execution metadata passed to a data-source task closure or adapter.
final class RequestExecutionContext {
  const RequestExecutionContext({
    required this.requestId,
    required this.metadata,
    required this.cancelToken,
    required this.attempt,
  });

  final String requestId;
  final RequestMetadata metadata;
  final RequestCancelToken cancelToken;
  final int attempt;
}

/// Hook for single-flight session refresh when a request receives `401`.
abstract interface class SessionRefresher {
  /// Returns `true` when the session was refreshed successfully.
  Future<bool> refreshSession();
}

/// Central orchestration gateway for all non-realtime backend operations.
abstract interface class RequestManager {
  Future<RequestResult<T>> execute<T>({
    required RequestMetadata metadata,
    required Future<T> Function(RequestExecutionContext ctx) task,
    RequestConfig config = const RequestConfig(),
    RequestCancelToken? cancelToken,
  });

  void pauseLowPriority();
  void resumeLowPriority();
  void pauseNormalPriority();
  void resumeNormalPriority();

  QueueDiagnostics get diagnostics;
}
