import 'package:equatable/equatable.dart';

/// Priority lanes for [PriorityRequestQueue].
enum RequestPriority { critical, high, normal, low }

/// Logical operation categories executed via `RequestManager`.
///
/// Realtime subscriptions are intentionally excluded because they are
/// long-lived connections managed by `RealtimeManager`.
enum RequestOperationType {
  supabaseDb,
  supabaseAuth,
  supabaseStorage,
  supabaseEdgeFunction,
  externalRest,
}

/// Retry parameters applied to a single request.
final class RetryConfig extends Equatable {
  const RetryConfig({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 400),
    this.maxDelay = const Duration(seconds: 20),
    this.maxTotalDuration = const Duration(seconds: 60),
    this.multiplier = 2.0,
    this.jitterFactor = 0.25,
    this.retryOnTimeout = true,
  }) : assert(maxAttempts >= 1, 'maxAttempts must be at least 1');

  const RetryConfig.none() : this(maxAttempts: 1);

  final int maxAttempts;
  final Duration initialDelay;
  final Duration maxDelay;
  final Duration maxTotalDuration;
  final double multiplier;
  final double jitterFactor;
  final bool retryOnTimeout;

  @override
  List<Object?> get props => [
    maxAttempts,
    initialDelay,
    maxDelay,
    maxTotalDuration,
    multiplier,
    jitterFactor,
    retryOnTimeout,
  ];
}

/// Non-PII metadata describing an operation for logging, metrics, dedupe,
/// idempotency, and offline persistence.
final class RequestMetadata extends Equatable {
  const RequestMetadata({
    required this.operationName,
    required this.operationType,
    this.dedupeKey,
    this.idempotencyKey,
    this.featureTag,
    this.isMutation = false,
    this.persistWhenOffline = false,
    this.allowAuthRefresh = true,
    this.tags = const <String, String>{},
  });

  /// Stable, non-PII identifier such as `messaging.sendMessage`.
  final String operationName;
  final RequestOperationType operationType;

  /// Key used to coalesce identical in-flight reads.
  final String? dedupeKey;

  /// Operation identity preserved across retries and offline replays.
  final String? idempotencyKey;

  final String? featureTag;

  /// Marks write operations so timeout retries require an [idempotencyKey].
  final bool isMutation;

  /// When `true` and offline, delegates to [QueuePersistence] instead of failing.
  final bool persistWhenOffline;

  /// Whether a `401` response may trigger a single-flight session refresh.
  final bool allowAuthRefresh;

  final Map<String, String> tags;

  @override
  List<Object?> get props => [
    operationName,
    operationType,
    dedupeKey,
    idempotencyKey,
    featureTag,
    isMutation,
    persistWhenOffline,
    allowAuthRefresh,
    tags,
  ];
}

/// Per-request execution options.
final class RequestConfig extends Equatable {
  const RequestConfig({
    this.priority = RequestPriority.normal,
    this.timeout = const Duration(seconds: 15),
    this.retry = const RetryConfig(),
    this.requiresConnectivity = true,
    this.coalesceInFlight = false,
  });

  final RequestPriority priority;
  final Duration timeout;
  final RetryConfig retry;
  final bool requiresConnectivity;

  /// When `true` and [RequestMetadata.dedupeKey] is non-null, concurrent
  /// identical requests share a single underlying execution.
  final bool coalesceInFlight;

  @override
  List<Object?> get props => [
    priority,
    timeout,
    retry,
    requiresConnectivity,
    coalesceInFlight,
  ];
}
