import '../../errors/app_failure.dart';
import '../request_manager/request_models.dart';

/// Determines whether a failed request should be retried.
abstract interface class RetryPolicy {
  bool shouldRetry({
    required AppFailure failure,
    required RequestMetadata metadata,
    required RetryConfig config,
    required int attempt,
    required Duration elapsed,
    required bool isCancelled,
  });
}

/// Default retry policy matching `docs/architecture.md`:
/// - Cancelled, auth, validation, conflict, not-found: never retry.
/// - Offline: never spin-retry immediately (defer/persist instead).
/// - Timeouts: retry only when allowed and mutations carry an `idempotencyKey`.
/// - Rate limit (`429`) & `5xx` / transient server failures: retry within budget.
final class DefaultRetryPolicy implements RetryPolicy {
  const DefaultRetryPolicy();

  @override
  bool shouldRetry({
    required AppFailure failure,
    required RequestMetadata metadata,
    required RetryConfig config,
    required int attempt,
    required Duration elapsed,
    required bool isCancelled,
  }) {
    if (isCancelled) return false;
    if (attempt >= config.maxAttempts) return false;
    if (elapsed >= config.maxTotalDuration) return false;

    if (failure is NetworkFailure) {
      if (failure.kind == NetworkFailureKind.offline) return false;
      if (failure.kind == NetworkFailureKind.timeout) {
        if (!config.retryOnTimeout) return false;
        if (metadata.isMutation && metadata.idempotencyKey == null) {
          return false;
        }
        return true;
      }
      return !metadata.isMutation || metadata.idempotencyKey != null;
    }

    if (failure is RateLimitFailure) return true;
    if (failure is ServerFailure) return failure.isRetryable;
    if (failure is StorageFailure) return failure.isRetryable;

    return false;
  }
}
