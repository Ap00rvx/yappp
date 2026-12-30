import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Root authentication BLoC owning session state and auth actions.
///
/// Uses `droppable()` on auth actions so rapid double-taps never trigger
/// duplicate sign-in/sign-up/OTP requests.
final class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required AuthRepository repository})
    : _repository = repository,
      super(
        repository.currentUser == null
            ? const AuthUnauthenticated()
            : AuthAuthenticated(repository.currentUser!),
      ) {
    on<AuthSubscriptionRequested>(_onSubscriptionRequested);
    on<AuthSessionChanged>(_onSessionChanged);
    on<AuthSignInRequested>(_onSignIn, transformer: droppable());
    on<AuthSignUpRequested>(_onSignUp, transformer: droppable());
    on<AuthOtpEmailRequested>(_onSendOtp, transformer: droppable());
    on<AuthSignOutRequested>(_onSignOut, transformer: droppable());
  }

  final AuthRepository _repository;
  StreamSubscription<AuthUser?>? _authSub;

  void _onSubscriptionRequested(
    AuthSubscriptionRequested event,
    Emitter<AuthState> emit,
  ) {
    unawaited(_authSub?.cancel());
    _authSub = _repository.authStateChanges.listen(
      (user) => add(AuthSessionChanged(user)),
    );
  }

  void _onSessionChanged(AuthSessionChanged event, Emitter<AuthState> emit) {
    final user = event.user;
    if (user != null) {
      emit(AuthAuthenticated(user));
    } else if (state is AuthAuthenticated || state is AuthInitial) {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _repository.signInWithPassword(
      email: event.email.trim(),
      password: event.password,
    );
    switch (result) {
      case RequestSuccess(:final data):
        emit(AuthAuthenticated(data));
      case RequestFailure(:final failure):
        emit(AuthFailureState(failure));
      case RequestCancelled():
        emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onSignUp(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _repository.signUpWithPassword(
      email: event.email.trim(),
      password: event.password,
      displayName: event.displayName,
    );
    switch (result) {
      case RequestSuccess(:final data):
        if (data != null) {
          emit(AuthAuthenticated(data));
        } else {
          emit(AuthAwaitingVerification(email: event.email.trim()));
        }
      case RequestFailure(:final failure):
        emit(AuthFailureState(failure));
      case RequestCancelled():
        emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onSendOtp(
    AuthOtpEmailRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _repository.sendOtpEmail(email: event.email.trim());
    switch (result) {
      case RequestSuccess():
        emit(AuthAwaitingVerification(email: event.email.trim()));
      case RequestFailure(:final failure):
        emit(AuthFailureState(failure));
      case RequestCancelled():
        emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _repository.signOut();
    switch (result) {
      case RequestSuccess():
      case RequestCancelled():
        emit(const AuthUnauthenticated());
      case RequestFailure(:final failure):
        emit(AuthFailureState(failure is AuthFailure ? failure : failure));
    }
  }

  @override
  Future<void> close() async {
    await _authSub?.cancel();
    return super.close();
  }
}
