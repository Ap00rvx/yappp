import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/app/app.dart';
import 'package:yappp/bootstrap/dependency_injection.dart';
import 'package:yappp/bootstrap/environment.dart';
import 'package:yappp/core/networking/connectivity/connectivity_monitor.dart';

class _OnlineFakeConnectivity implements ConnectivityMonitor {
  final _controller = StreamController<AppConnectivityStatus>.broadcast();

  @override
  AppConnectivityStatus get currentStatus => AppConnectivityStatus.online;

  @override
  bool get isOnline => true;

  @override
  Stream<AppConnectivityStatus> get statusStream => _controller.stream;

  @override
  Future<AppConnectivityStatus> checkReachability() async =>
      AppConnectivityStatus.online;

  @override
  void dispose() => unawaited(_controller.close());
}

void main() {
  setUp(() async {
    await configureDependencies(
      environment: const EnvironmentConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: 'anon-key',
      ),
      connectivityMonitor: _OnlineFakeConnectivity(),
      reset: true,
    );
  });

  testWidgets('renders dark-first foundation preview and navigates', (
    tester,
  ) async {
    await tester.pumpWidget(const YapppApp());
    await tester.pumpAndSettle();

    expect(find.text('yappp'), findsOneWidget);
    expect(find.text('Phase 1 — Foundation ready'), findsOneWidget);

    await tester.tap(find.text('Preview auth route'));
    await tester.pumpAndSettle();

    expect(find.text('Auth arrives in Phase 3'), findsOneWidget);
  });
}
