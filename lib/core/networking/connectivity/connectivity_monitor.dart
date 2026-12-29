import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Distinction between interface loss and actual backend reachability.
enum AppConnectivityStatus { online, offline, unreachable }

/// Monitors OS network interface changes paired with a reachability probe.
abstract interface class ConnectivityMonitor {
  AppConnectivityStatus get currentStatus;
  bool get isOnline;
  Stream<AppConnectivityStatus> get statusStream;

  /// Checks actual reachability right now (e.g., before replaying offline queue).
  Future<AppConnectivityStatus> checkReachability();

  void dispose();
}

/// Default implementation backed by `connectivity_plus` plus an injectable probe.
final class DefaultConnectivityMonitor implements ConnectivityMonitor {
  DefaultConnectivityMonitor({
    Connectivity? connectivity,
    Future<bool> Function()? reachabilityProbe,
  }) : _connectivity = connectivity ?? Connectivity(),
       _reachabilityProbe = reachabilityProbe {
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      unawaited(_handleInterfaceChange(results));
    });
  }

  final Connectivity _connectivity;
  final Future<bool> Function()? _reachabilityProbe;
  final StreamController<AppConnectivityStatus> _controller =
      StreamController<AppConnectivityStatus>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  AppConnectivityStatus _status = AppConnectivityStatus.online;

  @override
  AppConnectivityStatus get currentStatus => _status;

  @override
  bool get isOnline => _status == AppConnectivityStatus.online;

  @override
  Stream<AppConnectivityStatus> get statusStream => _controller.stream;

  @override
  Future<AppConnectivityStatus> checkReachability() async {
    final results = await _connectivity.checkConnectivity();
    return _evaluate(results);
  }

  Future<void> _handleInterfaceChange(List<ConnectivityResult> results) async {
    await _evaluate(results);
  }

  Future<AppConnectivityStatus> _evaluate(
    List<ConnectivityResult> results,
  ) async {
    final hasInterface = results.any(
      (result) => result != ConnectivityResult.none,
    );

    final next = !hasInterface
        ? AppConnectivityStatus.offline
        : (_reachabilityProbe == null
              ? AppConnectivityStatus.online
              : (await _safeProbe()
                    ? AppConnectivityStatus.online
                    : AppConnectivityStatus.unreachable));

    if (next != _status) {
      _status = next;
      if (!_controller.isClosed) {
        _controller.add(next);
      }
    }
    return next;
  }

  Future<bool> _safeProbe() async {
    try {
      return await _reachabilityProbe!();
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(_controller.close());
  }
}
