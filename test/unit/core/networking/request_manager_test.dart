import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/logging/app_logger.dart';
import 'package:yappp/core/logging/request_metrics.dart';
import 'package:yappp/core/networking/connectivity/connectivity_monitor.dart';
import 'package:yappp/core/networking/request_manager/request_adapter.dart';
import 'package:yappp/core/networking/request_manager/request_cancel_token.dart';
import 'package:yappp/core/networking/request_manager/request_manager_impl.dart';
import 'package:yappp/core/networking/request_manager/request_models.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/core/networking/request_queue/priority_request_queue.dart';
import 'package:yappp/core/networking/request_queue/queue_persistence.dart';
import 'package:yappp/core/networking/retry/retry_engine.dart';
import 'package:yappp/core/utils/clock.dart';
import 'package:yappp/core/utils/id_generator.dart';

class _FakeClock implements Clock {
  DateTime _now = DateTime.utc(2026);
  @override
  DateTime now() {
    _now = _now.add(const Duration(milliseconds: 10));
    return _now;
  }
}

class _SequentialIdGenerator implements IdGenerator {
  int _counter = 0;
  @override
  String nextId() => 'req-${++_counter}';
}

class _FakeConnectivityMonitor implements ConnectivityMonitor {
  AppConnectivityStatus status = AppConnectivityStatus.online;
  final _controller = StreamController<AppConnectivityStatus>.broadcast();

  @override
  AppConnectivityStatus get currentStatus => status;

  @override
  bool get isOnline => status == AppConnectivityStatus.online;

  @override
  Stream<AppConnectivityStatus> get statusStream => _controller.stream;

  @override
  Future<AppConnectivityStatus> checkReachability() async => status;

  @override
  void dispose() => unawaited(_controller.close());
}

class _RecordingQueuePersistence implements QueuePersistence {
  final persisted = <String>[];
  @override
  Future<void> persist({
    required String requestId,
    required RequestMetadata metadata,
    required RequestConfig config,
  }) async {
    persisted.add('$requestId:${metadata.operationName}');
  }
}

class _CountingSessionRefresher implements SessionRefresher {
  _CountingSessionRefresher({this.shouldSucceed = true});
  final bool shouldSucceed;
  int calls = 0;

  @override
  Future<bool> refreshSession() async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 15));
    return shouldSucceed;
  }
}

void main() {
  late _FakeConnectivityMonitor connectivity;
  late _RecordingQueuePersistence persistence;
  late RequestMetrics metrics;
  late AppLogger logger;

  DefaultRequestManager buildManager({SessionRefresher? refresher}) {
    return DefaultRequestManager(
      queue: PriorityRequestQueue(maxConcurrent: 4),
      retryEngine: RetryEngine(),
      connectivityMonitor: connectivity,
      logger: logger,
      metrics: metrics,
      idGenerator: _SequentialIdGenerator(),
      clock: _FakeClock(),
      queuePersistence: persistence,
      sessionRefresher: refresher,
      delayFn: (_, _) async {},
    );
  }

  setUp(() {
    connectivity = _FakeConnectivityMonitor();
    persistence = _RecordingQueuePersistence();
    metrics = RequestMetrics();
    logger = AppLogger(minLevel: LogLevel.critical, sink: (_) {});
  });

  tearDown(() => connectivity.dispose());

  test(
    'executes request, retries transient failure, and records metrics',
    () async {
      final manager = buildManager();
      var calls = 0;

      final result = await manager.execute<String>(
        metadata: const RequestMetadata(
          operationName: 'profile.get',
          operationType: RequestOperationType.supabaseDb,
        ),
        task: (_) async {
          calls++;
          if (calls == 1) {
            throw const ServerFailure(message: 'temporary', statusCode: 503);
          }
          return 'ok';
        },
      );

      expect(result, isA<RequestSuccess<String>>());
      expect((result as RequestSuccess<String>).data, 'ok');
      expect(result.attempts, 2);
      expect(metrics.snapshot().succeededCount, 1);
      expect(metrics.snapshot().retryCount, 1);
    },
  );

  test('coalesces identical in-flight read requests by dedupeKey', () async {
    final manager = buildManager();
    var calls = 0;
    const meta = RequestMetadata(
      operationName: 'profile.me',
      operationType: RequestOperationType.supabaseDb,
      dedupeKey: 'profile:me',
    );
    const cfg = RequestConfig(coalesceInFlight: true);

    final results = await Future.wait([
      manager.execute<int>(
        metadata: meta,
        config: cfg,
        task: (_) async {
          calls++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return 42;
        },
      ),
      manager.execute<int>(
        metadata: meta,
        config: cfg,
        task: (_) async {
          calls++;
          return 99;
        },
      ),
    ]);

    expect(calls, 1);
    expect((results[0] as RequestSuccess<int>).data, 42);
    expect((results[1] as RequestSuccess<int>).data, 42);
    expect(metrics.snapshot().deduplicatedCount, 1);
  });

  test('persists offline mutation when persistWhenOffline is true', () async {
    connectivity.status = AppConnectivityStatus.offline;
    final manager = buildManager();

    final result = await manager.execute<void>(
      metadata: const RequestMetadata(
        operationName: 'messaging.sendMessage',
        operationType: RequestOperationType.supabaseDb,
        isMutation: true,
        idempotencyKey: 'msg-1',
        persistWhenOffline: true,
      ),
      task: (_) async {},
    );

    expect(result, isA<RequestFailure<void>>());
    expect((result as RequestFailure<void>).queuedOffline, isTrue);
    expect(persistence.persisted, ['req-1:messaging.sendMessage']);
  });

  test(
    'performs single-flight 401 refresh across concurrent requests',
    () async {
      final refresher = _CountingSessionRefresher();
      var authed = false;

      final refreshingManager = DefaultRequestManager(
        queue: PriorityRequestQueue(maxConcurrent: 4),
        retryEngine: RetryEngine(),
        connectivityMonitor: connectivity,
        logger: logger,
        metrics: metrics,
        idGenerator: _SequentialIdGenerator(),
        clock: _FakeClock(),
        sessionRefresher: _CallbackRefresher(() async {
          final ok = await refresher.refreshSession();
          authed = ok;
          return ok;
        }),
        delayFn: (_, _) async {},
      );

      final results = await Future.wait([
        refreshingManager.execute<String>(
          metadata: const RequestMetadata(
            operationName: 'a',
            operationType: RequestOperationType.supabaseDb,
          ),
          task: (_) async {
            if (!authed) throw const AuthFailure.unauthorized();
            return 'ok:a';
          },
        ),
        refreshingManager.execute<String>(
          metadata: const RequestMetadata(
            operationName: 'b',
            operationType: RequestOperationType.supabaseDb,
          ),
          task: (_) async {
            if (!authed) throw const AuthFailure.unauthorized();
            return 'ok:b';
          },
        ),
      ]);

      expect(refresher.calls, 1);
      expect((results[0] as RequestSuccess<String>).data, 'ok:a');
      expect((results[1] as RequestSuccess<String>).data, 'ok:b');
    },
  );

  test('returns sessionExpired when single-flight refresh fails', () async {
    final refresher = _CountingSessionRefresher(shouldSucceed: false);
    final manager = buildManager(refresher: refresher);

    final result = await manager.execute<String>(
      metadata: const RequestMetadata(
        operationName: 'profile.me',
        operationType: RequestOperationType.supabaseDb,
      ),
      task: (_) async => throw const AuthFailure.unauthorized(),
    );

    expect(result, isA<RequestFailure<String>>());
    final failure = (result as RequestFailure<String>).failure;
    expect(failure, isA<AuthFailure>());
    expect((failure as AuthFailure).kind, AuthFailureKind.sessionExpired);
    expect(refresher.calls, 1);
  });

  test('returns RequestCancelled when cancelled before execution', () async {
    final manager = buildManager();
    final token = RequestCancelToken()..cancel('screen_disposed');

    final result = await manager.execute<String>(
      metadata: const RequestMetadata(
        operationName: 'search.users',
        operationType: RequestOperationType.supabaseDb,
      ),
      cancelToken: token,
      task: (_) async => 'never',
    );

    expect(result, isA<RequestCancelled<String>>());
    expect(metrics.snapshot().cancelledCount, 1);
  });
}

class _CallbackRefresher implements SessionRefresher {
  _CallbackRefresher(this._fn);
  final Future<bool> Function() _fn;
  @override
  Future<bool> refreshSession() => _fn();
}
