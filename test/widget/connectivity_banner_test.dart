import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/networking/connectivity/connectivity_monitor.dart';
import 'package:yappp/core/widgets/connectivity_banner.dart';

class _ControllableConnectivity implements ConnectivityMonitor {
  AppConnectivityStatus _status = AppConnectivityStatus.online;
  final _controller = StreamController<AppConnectivityStatus>.broadcast();

  void emit(AppConnectivityStatus next) {
    _status = next;
    _controller.add(next);
  }

  @override
  AppConnectivityStatus get currentStatus => _status;

  @override
  bool get isOnline => _status == AppConnectivityStatus.online;

  @override
  Stream<AppConnectivityStatus> get statusStream => _controller.stream;

  @override
  Future<AppConnectivityStatus> checkReachability() async => _status;

  @override
  void dispose() => unawaited(_controller.close());
}

void main() {
  testWidgets('ConnectivityBanner shows offline and hides when online', (
    tester,
  ) async {
    final monitor = _ControllableConnectivity();
    addTearDown(monitor.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConnectivityBanner(monitor: monitor)),
      ),
    );

    expect(find.textContaining('Offline'), findsNothing);

    monitor.emit(AppConnectivityStatus.offline);
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);

    monitor.emit(AppConnectivityStatus.online);
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsNothing);
  });
}
