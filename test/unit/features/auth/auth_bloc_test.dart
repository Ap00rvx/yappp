import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/features/auth/domain/entities/auth_user.dart';
import 'package:yappp/features/auth/domain/repositories/auth_repository.dart';
import 'package:yappp/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:yappp/features/auth/presentation/bloc/auth_event.dart';
import 'package:yappp/features/auth/presentation/bloc/auth_state.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  const testUser = AuthUser(
    id: 'user-1',
    email: 'apurva@yappp.app',
    displayName: 'Apurva',
    emailConfirmed: true,
  );

  late _MockAuthRepository repository;
  late StreamController<AuthUser?> authStream;

  setUp(() {
    repository = _MockAuthRepository();
    authStream = StreamController<AuthUser?>.broadcast();
    when(() => repository.currentUser).thenReturn(null);
    when(
      () => repository.authStateChanges,
    ).thenAnswer((_) => authStream.stream);
  });

  tearDown(() => authStream.close());

  blocTest<AuthBloc, AuthState>(
    'emits AuthLoading then AuthAuthenticated on sign in success',
    build: () {
      when(
        () => repository.signInWithPassword(
          email: 'apurva@yappp.app',
          password: 'password123',
        ),
      ).thenAnswer(
        (_) async => const RequestSuccess<AuthUser>(
          data: testUser,
          requestId: 'req-1',
          duration: Duration(milliseconds: 20),
        ),
      );
      return AuthBloc(repository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthSignInRequested(
        email: ' apurva@yappp.app ',
        password: 'password123',
      ),
    ),
    expect: () => const [AuthLoading(), AuthAuthenticated(testUser)],
  );

  blocTest<AuthBloc, AuthState>(
    'emits AuthLoading then AuthFailureState on invalid credentials',
    build: () {
      when(
        () => repository.signInWithPassword(
          email: 'bad@yappp.app',
          password: 'wrong',
        ),
      ).thenAnswer(
        (_) async => const RequestFailure<AuthUser>(
          failure: AuthFailure(
            kind: AuthFailureKind.invalidCredentials,
            message: 'Invalid login credentials',
          ),
          requestId: 'req-2',
          duration: Duration(milliseconds: 20),
        ),
      );
      return AuthBloc(repository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthSignInRequested(email: 'bad@yappp.app', password: 'wrong'),
    ),
    expect: () => const [
      AuthLoading(),
      AuthFailureState(
        AuthFailure(
          kind: AuthFailureKind.invalidCredentials,
          message: 'Invalid login credentials',
        ),
      ),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'emits AuthAwaitingVerification when signUp requires email confirmation',
    build: () {
      when(
        () => repository.signUpWithPassword(
          email: 'new@yappp.app',
          password: 'password123',
          displayName: 'New User',
        ),
      ).thenAnswer(
        (_) async => const RequestSuccess<AuthUser?>(
          data: null,
          requestId: 'req-3',
          duration: Duration(milliseconds: 20),
        ),
      );
      return AuthBloc(repository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthSignUpRequested(
        email: 'new@yappp.app',
        password: 'password123',
        displayName: 'New User',
      ),
    ),
    expect: () => const [
      AuthLoading(),
      AuthAwaitingVerification(email: 'new@yappp.app'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'emits AuthAwaitingVerification when magic link OTP succeeds',
    build: () {
      when(() => repository.sendOtpEmail(email: 'otp@yappp.app')).thenAnswer(
        (_) async => const RequestSuccess<void>(
          data: null,
          requestId: 'req-4',
          duration: Duration(milliseconds: 15),
        ),
      );
      return AuthBloc(repository: repository);
    },
    act: (bloc) =>
        bloc.add(const AuthOtpEmailRequested(email: 'otp@yappp.app')),
    expect: () => const [
      AuthLoading(),
      AuthAwaitingVerification(email: 'otp@yappp.app'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'reacts to authStateChanges stream updates',
    build: () => AuthBloc(repository: repository),
    act: (bloc) async {
      bloc.add(const AuthSubscriptionRequested());
      await Future<void>.delayed(Duration.zero);
      authStream.add(testUser);
      await Future<void>.delayed(Duration.zero);
      authStream.add(null);
    },
    expect: () => const [AuthAuthenticated(testUser), AuthUnauthenticated()],
  );
}
