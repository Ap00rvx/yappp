import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../domain/entities/auth_user.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  bool get isAuthenticated => this is AuthAuthenticated;

  @override
  List<Object?> get props => const [];
}

final class AuthInitial extends AuthState {
  const AuthInitial();
}

final class AuthLoading extends AuthState {
  const AuthLoading();
}

final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);
  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.message});
  final String? message;

  @override
  List<Object?> get props => [message];
}

final class AuthAwaitingVerification extends AuthState {
  const AuthAwaitingVerification({required this.email});
  final String email;

  @override
  List<Object?> get props => [email];
}

final class AuthFailureState extends AuthState {
  const AuthFailureState(this.failure);
  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
