import 'package:equatable/equatable.dart';

/// Domain-safe error hierarchy used across repositories, BLoCs, and networking.
///
/// Technical SDK exceptions are mapped into [AppFailure] inside `core/errors/`
/// and never leak directly into the presentation layer.
sealed class AppFailure extends Equatable {
  const AppFailure({required this.message, this.code, this.cause});

  /// Technical or diagnostic message (safe for redacted logging).
  final String message;

  /// Optional stable machine-readable code (e.g., HTTP or domain code).
  final String? code;

  /// Optional underlying cause object for diagnostics.
  final Object? cause;

  /// Whether this failure is safe to retry automatically when policy allows.
  bool get isRetryable;

  @override
  List<Object?> get props => [message, code];
}

enum NetworkFailureKind { offline, timeout, serverUnreachable }

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    required this.kind,
    required super.message,
    super.code,
    super.cause,
  });

  const NetworkFailure.offline()
    : this(
        kind: NetworkFailureKind.offline,
        message: 'No internet connection.',
        code: 'network_offline',
      );

  const NetworkFailure.timeout()
    : this(
        kind: NetworkFailureKind.timeout,
        message: 'Request timed out.',
        code: 'network_timeout',
      );

  const NetworkFailure.serverUnreachable()
    : this(
        kind: NetworkFailureKind.serverUnreachable,
        message: 'Unable to reach the server.',
        code: 'server_unreachable',
      );

  final NetworkFailureKind kind;

  @override
  bool get isRetryable => true;

  @override
  List<Object?> get props => [kind, message, code];
}

enum AuthFailureKind {
  invalidCredentials,
  sessionExpired,
  unauthorized,
  forbidden,
}

final class AuthFailure extends AppFailure {
  const AuthFailure({
    required this.kind,
    required super.message,
    super.code,
    super.cause,
  });

  const AuthFailure.sessionExpired()
    : this(
        kind: AuthFailureKind.sessionExpired,
        message: 'Session has expired.',
        code: 'auth_session_expired',
      );

  const AuthFailure.unauthorized()
    : this(
        kind: AuthFailureKind.unauthorized,
        message: 'Authentication required.',
        code: 'auth_unauthorized',
      );

  const AuthFailure.forbidden()
    : this(
        kind: AuthFailureKind.forbidden,
        message: 'You do not have permission to perform this action.',
        code: 'auth_forbidden',
      );

  final AuthFailureKind kind;

  @override
  bool get isRetryable => false;

  @override
  List<Object?> get props => [kind, message, code];
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({
    required super.message,
    this.fieldErrors = const <String, String>{},
    super.code = 'validation_error',
    super.cause,
  });

  final Map<String, String> fieldErrors;

  @override
  bool get isRetryable => false;

  @override
  List<Object?> get props => [message, code, fieldErrors];
}

final class RateLimitFailure extends AppFailure {
  const RateLimitFailure({
    required super.message,
    this.retryAfter,
    super.code = 'rate_limited',
    super.cause,
  });

  final Duration? retryAfter;

  @override
  bool get isRetryable => true;

  @override
  List<Object?> get props => [message, code, retryAfter];
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure({
    required super.message,
    super.code = 'conflict',
    super.cause,
  });

  @override
  bool get isRetryable => false;
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure({
    required super.message,
    super.code = 'not_found',
    super.cause,
  });

  @override
  bool get isRetryable => false;
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    required super.message,
    this.statusCode,
    super.code = 'server_error',
    super.cause,
  });

  final int? statusCode;

  @override
  bool get isRetryable => statusCode == null || statusCode! >= 500;

  @override
  List<Object?> get props => [message, code, statusCode];
}

enum StorageFailureKind { quotaExceeded, uploadFailed, notFound }

final class StorageFailure extends AppFailure {
  const StorageFailure({
    required this.kind,
    required super.message,
    super.code,
    super.cause,
  });

  final StorageFailureKind kind;

  @override
  bool get isRetryable => kind == StorageFailureKind.uploadFailed;

  @override
  List<Object?> get props => [kind, message, code];
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({
    required super.message,
    super.code = 'unexpected_error',
    super.cause,
  });

  @override
  bool get isRetryable => false;
}
