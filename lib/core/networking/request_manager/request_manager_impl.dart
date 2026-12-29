import 'dart:async';

import '../../errors/app_failure.dart';
import '../../errors/error_mapper.dart';
import '../../logging/app_logger.dart';
import '../../logging/request_metrics.dart';
import '../../utils/clock.dart';
import '../../utils/id_generator.dart';
import '../connectivity/connectivity_monitor.dart';
import '../request_queue/priority_request_queue.dart';
import '../request_queue/queue_diagnostics.dart';
import '../request_queue/queue_persistence.dart';
import '../retry/retry_engine.dart';
import 'deduplicator.dart';
import 'request_adapter.dart';
import 'request_cancel_token.dart';
import 'request_models.dart';
import 'request_result.dart';
import 'request_status.dart';

/// Default implementation of [RequestManager] orchestrating:
/// - In-flight read deduplication
/// - 4-lane priority FIFO scheduling & concurrency caps
/// - Connectivity checks & offline persistence hook
/// - Timeouts & cooperative cancellation
/// - Single-flight `401` session refresh (at most once per request)
/// - Exponential backoff + jitter retries with `Retry-After` support
/// - Structured redacted logging & metrics
final class DefaultRequestManager implements RequestManager {
  DefaultRequestManager({
    required PriorityRequestQueue queue,
    required RetryEngine retryEngine,
    required ConnectivityMonitor connectivityMonitor,
    required AppLogger logger,
    required RequestMetrics metrics,
    required IdGenerator idGenerator,
    Clock clock = const SystemClock(),
    ErrorMapper errorMapper = const ErrorMapper(),
    InFlightDeduplicator? deduplicator,
    QueuePersistence queuePersistence = const NoOpQueuePersistence(),
    SessionRefresher? sessionRefresher,
    Future<void> Function(Duration delay, RequestCancelToken token)? delayFn,
    void Function(RequestLifecycleEvent event)? onEvent,
  }) : _queue = queue,
       _retryEngine = retryEngine,
       _connectivityMonitor = connectivityMonitor,
       _logger = logger,
       _metrics = metrics,
       _idGenerator = idGenerator,
       _clock = clock,
       _errorMapper = errorMapper,
       _deduplicator = deduplicator ?? InFlightDeduplicator(),
       _queuePersistence = queuePersistence,
       _sessionRefresher = sessionRefresher,
       _delayFn = delayFn ?? _defaultDelay,
       _onEvent = onEvent;

  final PriorityRequestQueue _queue;
  final RetryEngine _retryEngine;
  final ConnectivityMonitor _connectivityMonitor;
  final AppLogger _logger;
  final RequestMetrics _metrics;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final ErrorMapper _errorMapper;
  final InFlightDeduplicator _deduplicator;
  final QueuePersistence _queuePersistence;
  final SessionRefresher? _sessionRefresher;
  final Future<void> Function(Duration delay, RequestCancelToken token)
  _delayFn;
  final void Function(RequestLifecycleEvent event)? _onEvent;

  Future<bool>? _activeRefresh;

  @override
  QueueDiagnostics get diagnostics => _queue.diagnostics;

  @override
  void pauseLowPriority() => _queue.pause(RequestPriority.low);

  @override
  void resumeLowPriority() => _queue.resume(RequestPriority.low);

  @override
  void pauseNormalPriority() => _queue.pause(RequestPriority.normal);

  @override
  void resumeNormalPriority() => _queue.resume(RequestPriority.normal);

  @override
  Future<RequestResult<T>> execute<T>({
    required RequestMetadata metadata,
    required Future<T> Function(RequestExecutionContext ctx) task,
    RequestConfig config = const RequestConfig(),
    RequestCancelToken? cancelToken,
  }) {
    final token = cancelToken ?? RequestCancelToken();
    final dedupeKey = config.coalesceInFlight ? metadata.dedupeKey : null;

    if (dedupeKey != null) {
      return _deduplicator.run<T>(
        key: dedupeKey,
        onDeduplicated: () {
          _metrics.recordDeduplicated();
          _logger.debug(
            'Deduplicated in-flight request',
            tag: 'request',
            data: {'operation': metadata.operationName},
          );
        },
        factory: () => _executeInternal<T>(
          metadata: metadata,
          task: task,
          config: config,
          cancelToken: token,
        ),
      );
    }

    return _executeInternal<T>(
      metadata: metadata,
      task: task,
      config: config,
      cancelToken: token,
    );
  }

  Future<RequestResult<T>> _executeInternal<T>({
    required RequestMetadata metadata,
    required Future<T> Function(RequestExecutionContext ctx) task,
    required RequestConfig config,
    required RequestCancelToken cancelToken,
  }) async {
    final requestId = _idGenerator.nextId();
    final startedAt = _clock.now();
    _metrics.recordStart();
    _emit(requestId, metadata.operationName, RequestStatus.created, 0);

    if (cancelToken.isCancelled) {
      return _cancelled<T>(requestId, startedAt, metadata, cancelToken.reason);
    }

    if (config.requiresConnectivity && !_connectivityMonitor.isOnline) {
      if (metadata.persistWhenOffline) {
        await _queuePersistence.persist(
          requestId: requestId,
          metadata: metadata,
          config: config,
        );
        _emit(
          requestId,
          metadata.operationName,
          RequestStatus.persistedOffline,
          0,
        );
        final duration = _clock.now().difference(startedAt);
        _metrics.recordFailure(duration);
        return RequestFailure<T>(
          failure: const NetworkFailure.offline(),
          requestId: requestId,
          duration: duration,
          attempts: 0,
          queuedOffline: true,
        );
      }

      const failure = NetworkFailure.offline();
      return _failed<T>(requestId, startedAt, metadata, failure, 0);
    }

    var attempt = 0;
    var refreshedAuth = false;

    while (true) {
      attempt++;
      _emit(requestId, metadata.operationName, RequestStatus.queued, attempt);

      try {
        final data = await _queue.enqueue<T>(
          priority: config.priority,
          cancelToken: cancelToken,
          run: () async {
            _emit(
              requestId,
              metadata.operationName,
              RequestStatus.running,
              attempt,
            );
            final ctx = RequestExecutionContext(
              requestId: requestId,
              metadata: metadata,
              cancelToken: cancelToken,
              attempt: attempt,
            );
            return task(ctx).timeout(config.timeout);
          },
        );

        if (cancelToken.isCancelled) {
          return _cancelled<T>(
            requestId,
            startedAt,
            metadata,
            cancelToken.reason,
          );
        }

        final duration = _clock.now().difference(startedAt);
        _metrics.recordSuccess(duration);
        _emit(
          requestId,
          metadata.operationName,
          RequestStatus.succeeded,
          attempt,
        );
        _logger.info(
          'Request succeeded',
          tag: 'request',
          data: {
            'requestId': requestId,
            'operation': metadata.operationName,
            'type': metadata.operationType.name,
            'priority': config.priority.name,
            'attempt': attempt,
            'durationMs': duration.inMilliseconds,
          },
        );

        return RequestSuccess<T>(
          data: data,
          requestId: requestId,
          duration: duration,
          attempts: attempt,
        );
      } on QueuedTaskCancelledException catch (e) {
        return _cancelled<T>(requestId, startedAt, metadata, e.reason);
      } catch (error, stackTrace) {
        if (cancelToken.isCancelled) {
          return _cancelled<T>(
            requestId,
            startedAt,
            metadata,
            cancelToken.reason,
          );
        }

        final failure = _errorMapper.map(error, stackTrace);

        // Single-flight 401 refresh: at most once per request.
        if (failure is AuthFailure &&
            failure.kind == AuthFailureKind.unauthorized &&
            metadata.allowAuthRefresh &&
            !refreshedAuth &&
            _sessionRefresher != null) {
          refreshedAuth = true;
          _emit(
            requestId,
            metadata.operationName,
            RequestStatus.authRefreshing,
            attempt,
          );
          final refreshed = await _refreshSessionSingleFlight();
          if (refreshed) {
            attempt--; // Do not consume a retry attempt for token refresh.
            continue;
          }
          return _failed<T>(
            requestId,
            startedAt,
            metadata,
            const AuthFailure.sessionExpired(),
            attempt,
          );
        }

        final elapsed = _clock.now().difference(startedAt);
        final shouldRetry = _retryEngine.shouldRetry(
          failure: failure,
          metadata: metadata,
          config: config.retry,
          attempt: attempt,
          elapsed: elapsed,
          isCancelled: cancelToken.isCancelled,
        );

        if (!shouldRetry) {
          return _failed<T>(requestId, startedAt, metadata, failure, attempt);
        }

        final delay = _retryEngine.computeDelay(
          failure: failure,
          config: config.retry,
          attempt: attempt,
        );
        _metrics.recordRetry();
        _emit(
          requestId,
          metadata.operationName,
          RequestStatus.retryScheduled,
          attempt,
        );
        _logger.warning(
          'Scheduling request retry',
          tag: 'request',
          data: {
            'requestId': requestId,
            'operation': metadata.operationName,
            'attempt': attempt,
            'delayMs': delay.inMilliseconds,
            'code': failure.code,
          },
        );

        await _delayFn(delay, cancelToken);
        if (cancelToken.isCancelled) {
          return _cancelled<T>(
            requestId,
            startedAt,
            metadata,
            cancelToken.reason,
          );
        }
      }
    }
  }

  Future<bool> _refreshSessionSingleFlight() {
    final existing = _activeRefresh;
    if (existing != null) return existing;

    final future = _sessionRefresher!.refreshSession().catchError((_) => false);
    _activeRefresh = future.whenComplete(() {
      if (identical(_activeRefresh, future)) {
        _activeRefresh = null;
      }
    });
    return _activeRefresh!;
  }

  RequestCancelled<T> _cancelled<T>(
    String requestId,
    DateTime startedAt,
    RequestMetadata metadata,
    String? reason,
  ) {
    final duration = _clock.now().difference(startedAt);
    _metrics.recordCancelled(duration);
    _emit(requestId, metadata.operationName, RequestStatus.cancelled, 0);
    _logger.debug(
      'Request cancelled',
      tag: 'request',
      data: {
        'requestId': requestId,
        'operation': metadata.operationName,
        'durationMs': duration.inMilliseconds,
      },
    );
    return RequestCancelled<T>(
      requestId: requestId,
      duration: duration,
      reason: reason,
    );
  }

  RequestFailure<T> _failed<T>(
    String requestId,
    DateTime startedAt,
    RequestMetadata metadata,
    AppFailure failure,
    int attempts,
  ) {
    final duration = _clock.now().difference(startedAt);
    _metrics.recordFailure(duration);
    _emit(requestId, metadata.operationName, RequestStatus.failed, attempts);
    _logger.warning(
      'Request failed',
      tag: 'request',
      data: {
        'requestId': requestId,
        'operation': metadata.operationName,
        'attempts': attempts,
        'code': failure.code,
        'durationMs': duration.inMilliseconds,
      },
      error: failure,
    );
    return RequestFailure<T>(
      failure: failure,
      requestId: requestId,
      duration: duration,
      attempts: attempts,
    );
  }

  void _emit(
    String requestId,
    String operationName,
    RequestStatus status,
    int attempt,
  ) {
    _onEvent?.call(
      RequestLifecycleEvent(
        requestId: requestId,
        operationName: operationName,
        status: status,
        attempt: attempt,
        timestamp: _clock.now(),
      ),
    );
  }

  static Future<void> _defaultDelay(
    Duration delay,
    RequestCancelToken token,
  ) async {
    if (delay <= Duration.zero || token.isCancelled) return;
    final completer = Completer<void>();
    final timer = Timer(delay, () {
      if (!completer.isCompleted) completer.complete();
    });
    token.onCancel(() {
      timer.cancel();
      if (!completer.isCompleted) completer.complete();
    });
    await completer.future;
  }
}
