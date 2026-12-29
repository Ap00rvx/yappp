import 'dart:math';

import '../../errors/app_failure.dart';
import '../request_manager/request_models.dart';
import 'retry_policy.dart';

/// Computes retry eligibility and backoff delays with bounded jitter.
final class RetryEngine {
  RetryEngine({this.policy = const DefaultRetryPolicy(), Random? random})
    : _random = random ?? Random();

  final RetryPolicy policy;
  final Random _random;

  bool shouldRetry({
    required AppFailure failure,
    required RequestMetadata metadata,
    required RetryConfig config,
    required int attempt,
    required Duration elapsed,
    required bool isCancelled,
  }) {
    return policy.shouldRetry(
      failure: failure,
      metadata: metadata,
      config: config,
      attempt: attempt,
      elapsed: elapsed,
      isCancelled: isCancelled,
    );
  }

  /// Calculates the wait duration before retry after failed [attempt] (1-based).
  ///
  /// Respects [RateLimitFailure.retryAfter] when provided (clamped to `maxDelay`).
  Duration computeDelay({
    required AppFailure failure,
    required RetryConfig config,
    required int attempt,
  }) {
    if (failure is RateLimitFailure && failure.retryAfter != null) {
      final requested = failure.retryAfter!;
      if (requested <= Duration.zero) return Duration.zero;
      return requested > config.maxDelay ? config.maxDelay : requested;
    }

    final exponent = max(0, attempt - 1);
    final rawMs =
        config.initialDelay.inMilliseconds * pow(config.multiplier, exponent);
    final clampedMs = min(rawMs, config.maxDelay.inMilliseconds.toDouble());

    final jitter = config.jitterFactor <= 0
        ? 0.0
        : ((_random.nextDouble() * 2) - 1) * config.jitterFactor;
    final jitteredMs = max(0, (clampedMs * (1 + jitter)).round());

    return Duration(
      milliseconds: min(jitteredMs, config.maxDelay.inMilliseconds),
    );
  }
}
