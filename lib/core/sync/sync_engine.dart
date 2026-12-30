import 'dart:async';

import '../logging/app_logger.dart';
import '../networking/connectivity/connectivity_monitor.dart';
import 'outbox_item.dart';
import 'outbox_store.dart';

typedef OutboxDispatcher = Future<bool> Function(OutboxItem item);

/// Drains queued offline operations in causal FIFO order whenever the backend
/// becomes truly reachable.
final class SyncEngine {
  SyncEngine({
    required OutboxStore outboxStore,
    required ConnectivityMonitor connectivityMonitor,
    required AppLogger logger,
    required OutboxDispatcher dispatcher,
    this.maxAttempts = 5,
  }) : _outboxStore = outboxStore,
       _connectivityMonitor = connectivityMonitor,
       _logger = logger,
       _dispatcher = dispatcher;

  final OutboxStore _outboxStore;
  final ConnectivityMonitor _connectivityMonitor;
  final AppLogger _logger;
  final OutboxDispatcher _dispatcher;
  final int maxAttempts;

  StreamSubscription<AppConnectivityStatus>? _connectivitySub;
  bool _isDraining = false;

  void start() {
    unawaited(_connectivitySub?.cancel());
    _connectivitySub = _connectivityMonitor.statusStream.listen((status) {
      if (status == AppConnectivityStatus.online) {
        unawaited(drain());
      }
    });
  }

  Future<void> enqueue(OutboxItem item) async {
    await _outboxStore.enqueue(item);
    if (_connectivityMonitor.isOnline) {
      unawaited(drain());
    }
  }

  /// Drains pending items FIFO; stops early if connectivity drops mid-sync.
  Future<int> drain() async {
    if (_isDraining) return 0;
    _isDraining = true;
    var synced = 0;

    try {
      final reachability = await _connectivityMonitor.checkReachability();
      if (reachability != AppConnectivityStatus.online) return 0;

      final pending = await _outboxStore.loadPending();
      for (final item in pending) {
        if (!_connectivityMonitor.isOnline) break;
        if (item.attempts >= maxAttempts) continue;

        final ok = await _dispatcher(item);
        if (ok) {
          await _outboxStore.remove(item.id);
          synced++;
        } else {
          await _outboxStore.update(item.incrementAttempts());
          _logger.warning(
            'Outbox item sync failed; will retry',
            tag: 'sync',
            data: {'id': item.id, 'attempts': item.attempts + 1},
          );
          break;
        }
      }
    } finally {
      _isDraining = false;
    }

    return synced;
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
  }
}
