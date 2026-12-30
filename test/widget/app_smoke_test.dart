import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/app/app.dart';
import 'package:yappp/bootstrap/dependency_injection.dart';
import 'package:yappp/bootstrap/environment.dart';
import 'package:yappp/core/networking/connectivity/connectivity_monitor.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/features/auth/domain/entities/auth_user.dart';
import 'package:yappp/features/auth/domain/repositories/auth_repository.dart';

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

class _FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<RequestResult<AuthUser>> signInWithPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthUser(
      id: 'u1',
      email: email,
      displayName: 'Apurva',
      emailConfirmed: true,
    );
    _controller.add(_user);
    return RequestSuccess<AuthUser>(
      data: _user!,
      requestId: 'r1',
      duration: Duration.zero,
    );
  }

  @override
  Future<RequestResult<AuthUser?>> signUpWithPassword({
    required String email,
    required String password,
    String? displayName,
  }) async => const RequestSuccess<AuthUser?>(
    data: null,
    requestId: 'r2',
    duration: Duration.zero,
  );

  @override
  Future<RequestResult<void>> sendOtpEmail({required String email}) async =>
      const RequestSuccess<void>(
        data: null,
        requestId: 'r3',
        duration: Duration.zero,
      );

  @override
  Future<RequestResult<void>> signOut() async {
    _user = null;
    _controller.add(null);
    return const RequestSuccess<void>(
      data: null,
      requestId: 'r4',
      duration: Duration.zero,
    );
  }
}

void main() {
  setUp(() async {
    await configureDependencies(
      environment: const EnvironmentConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_test',
      ),
      connectivityMonitor: _OnlineFakeConnectivity(),
      authRepository: _FakeAuthRepository(),
      reset: true,
    );
  });

  testWidgets('guides unauthenticated users from Onboarding to AuthScreen', (
    tester,
  ) async {
    await tester.pumpWidget(const YapppApp());
    await tester.pumpAndSettle();

    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
  });
}
