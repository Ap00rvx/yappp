import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/logging/app_logger.dart';
import 'package:yappp/core/networking/connectivity/connectivity_monitor.dart';
import 'package:yappp/core/sync/outbox_item.dart';
import 'package:yappp/core/sync/outbox_store.dart';
import 'package:yappp/core/sync/sync_engine.dart';

class _FakeConnectivity implements ConnectivityMonitor {
  AppConnectivityStatus status = AppConnectivityStatus.offline;
  final _controller = StreamController<AppConnectivityStatus>.broadcast();

  void emitStatus(AppConnectivityStatus next) {
    status = next;
    _controller.add(next);
  }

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

void main() {
  late _FakeConnectivity connectivity;
  late InMemoryOutboxStore store;
  late AppLogger logger;

  setUp(() {
    connectivity = _FakeConnectivity();
    store = InMemoryOutboxStore();
    logger = AppLogger(minLevel: LogLevel.critical, sink: (_) {});
  });

  tearDown(() => connectivity.dispose());

  test('queues offline and drains FIFO once backend is reachable', () async {
    final dispatched = <String>[];
    final engine = SyncEngine(
      outboxStore: store,
      connectivityMonitor: connectivity,
      logger: logger,
      dispatcher: (item) async {
        dispatched.add(item.idempotencyKey);
        return true;
      },
    )..start();

    await engine.enqueue(
      OutboxItem(
        id: '1',
        operationType: 'send_message',
        conversationId: 'c1',
        idempotencyKey: 'msg-1',
        payload: const {'body': 'first'},
        createdAt: DateTime.utc(2026, 12, 30, 12),
      ),
    );
    await engine.enqueue(
      OutboxItem(
        id: '2',
        operationType: 'send_message',
        conversationId: 'c1',
        idempotencyKey: 'msg-2',
        payload: const {'body': 'second'},
        createdAt: DateTime.utc(2026, 12, 30, 12, 0, 1),
      ),
    );

    expect(dispatched, isEmpty);

    connectivity.emitStatus(AppConnectivityStatus.online);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(dispatched, ['msg-1', 'msg-2']);
    expect(await store.loadPending(), isEmpty);
    await engine.dispose();
  });

  test('increments attempts and stops FIFO on failure', () async {
    final engine = SyncEngine(
      outboxStore: store,
      connectivityMonitor: connectivity,
      logger: logger,
      dispatcher: (_) async => false,
    );
    connectivity.status = AppConnectivityStatus.online;

    await store.enqueue(
      OutboxItem(
        id: '1',
        operationType: 'send_message',
        conversationId: 'c1',
        idempotencyKey: 'msg-1',
        payload: const {'body': 'first'},
        createdAt: DateTime.utc(2026, 12, 30, 12),
      ),
    );
    await store.enqueue(
      OutboxItem(
        id: '2',
        operationType: 'send_message',
        conversationId: 'c1',
        idempotencyKey: 'msg-2',
        payload: const {'body': 'second'},
        createdAt: DateTime.utc(2026, 12, 30, 12, 0, 1),
      ),
    );

    final synced = await engine.drain();
    final remaining = await store.loadPending();

    expect(synced, 0);
    expect(remaining, hasLength(2));
    expect(remaining.first.attempts, 1);
    expect(remaining.last.attempts, 0);
    await engine.dispose();
  });
}
