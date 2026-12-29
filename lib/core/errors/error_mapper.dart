import 'dart:async';
import 'dart:io';

import 'app_failure.dart';

/// Maps raw Dart/IO/HTTP exceptions into strongly typed [AppFailure] values.
///
/// Phase 2 & 3 extend this with `DioException` and Supabase exception mappers
/// without changing presentation or domain code.
final class ErrorMapper {
  const ErrorMapper();

  AppFailure map(Object error, [StackTrace? stackTrace]) {
    if (error is AppFailure) return error;

    if (error is TimeoutException) {
      return NetworkFailure(
        kind: NetworkFailureKind.timeout,
        message: error.message ?? 'Request timed out.',
        code: 'network_timeout',
        cause: error,
      );
    }

    if (error is SocketException) {
      return NetworkFailure(
        kind: NetworkFailureKind.serverUnreachable,
        message: error.message,
        code: 'socket_error',
        cause: error,
      );
    }

    if (error is FormatException) {
      return ValidationFailure(
        message: error.message,
        code: 'format_error',
        cause: error,
      );
    }

    return UnexpectedFailure(message: error.toString(), cause: error);
  }

  /// Maps an HTTP status code to the corresponding [AppFailure].
  AppFailure mapStatusCode(
    int statusCode, {
    String? message,
    Duration? retryAfter,
    Object? cause,
  }) {
    final text = message ?? 'Request failed with status $statusCode.';

    return switch (statusCode) {
      400 || 422 => ValidationFailure(
        message: text,
        code: 'http_$statusCode',
        cause: cause,
      ),
      401 => AuthFailure(
        kind: AuthFailureKind.unauthorized,
        message: text,
        code: 'http_401',
        cause: cause,
      ),
      403 => AuthFailure(
        kind: AuthFailureKind.forbidden,
        message: text,
        code: 'http_403',
        cause: cause,
      ),
      404 => NotFoundFailure(message: text, code: 'http_404', cause: cause),
      409 => ConflictFailure(message: text, code: 'http_409', cause: cause),
      429 => RateLimitFailure(
        message: text,
        retryAfter: retryAfter,
        code: 'http_429',
        cause: cause,
      ),
      >= 500 && < 600 => ServerFailure(
        message: text,
        statusCode: statusCode,
        code: 'http_$statusCode',
        cause: cause,
      ),
      _ => UnexpectedFailure(
        message: text,
        code: 'http_$statusCode',
        cause: cause,
      ),
    };
  }
}
