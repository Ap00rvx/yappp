import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_failure.dart';
import '../errors/error_mapper.dart';

/// Extends [ErrorMapper] with Supabase SDK exception conversions.
///
/// Keeps all `supabase_flutter` exception imports isolated inside `core/`.
final class SupabaseErrorMapper extends ErrorMapper {
  const SupabaseErrorMapper();

  @override
  AppFailure map(Object error, [StackTrace? stackTrace]) {
    if (error is AppFailure) return error;

    if (error is AuthException) {
      return _mapAuthException(error);
    }

    if (error is PostgrestException) {
      return _mapPostgrestException(error);
    }

    if (error is StorageException) {
      return _mapStorageException(error);
    }

    if (error is FunctionException) {
      return _mapFunctionException(error);
    }

    return super.map(error, stackTrace);
  }

  AppFailure _mapAuthException(AuthException error) {
    final code = error.code ?? error.statusCode;
    final statusCode = int.tryParse(error.statusCode ?? '');
    final lower = error.message.toLowerCase();

    if (lower.contains('invalid login credentials') ||
        code == 'invalid_credentials') {
      return AuthFailure(
        kind: AuthFailureKind.invalidCredentials,
        message: error.message,
        code: code ?? 'invalid_credentials',
        cause: error,
      );
    }

    if (statusCode == 429 || code == 'over_request_rate_limit') {
      return RateLimitFailure(
        message: error.message,
        code: code ?? 'auth_rate_limited',
        cause: error,
      );
    }

    if (statusCode == 401 ||
        lower.contains('jwt expired') ||
        lower.contains('session')) {
      return AuthFailure(
        kind: AuthFailureKind.unauthorized,
        message: error.message,
        code: code ?? 'auth_unauthorized',
        cause: error,
      );
    }

    if (statusCode == 403) {
      return AuthFailure(
        kind: AuthFailureKind.forbidden,
        message: error.message,
        code: code ?? 'auth_forbidden',
        cause: error,
      );
    }

    if (statusCode != null && statusCode >= 500) {
      return ServerFailure(
        message: error.message,
        statusCode: statusCode,
        code: code ?? 'auth_server_error',
        cause: error,
      );
    }

    return ValidationFailure(
      message: error.message,
      code: code ?? 'auth_error',
      cause: error,
    );
  }

  AppFailure _mapPostgrestException(PostgrestException error) {
    return switch (error.code) {
      '23505' => ConflictFailure(
        message: error.message,
        code: error.code,
        cause: error,
      ),
      '22P02' || '23502' || '23514' => ValidationFailure(
        message: error.message,
        code: error.code,
        cause: error,
      ),
      '42501' => AuthFailure(
        kind: AuthFailureKind.forbidden,
        message: error.message,
        code: error.code,
        cause: error,
      ),
      'PGRST301' || 'PGRST302' => AuthFailure(
        kind: AuthFailureKind.unauthorized,
        message: error.message,
        code: error.code,
        cause: error,
      ),
      'PGRST116' => NotFoundFailure(
        message: error.message,
        code: error.code,
        cause: error,
      ),
      _ => ServerFailure(
        message: error.message,
        code: error.code ?? 'postgrest_error',
        cause: error,
      ),
    };
  }

  AppFailure _mapStorageException(StorageException error) {
    final statusCode = int.tryParse(error.statusCode ?? '');
    if (statusCode == 404) {
      return StorageFailure(
        kind: StorageFailureKind.notFound,
        message: error.message,
        code: error.statusCode,
        cause: error,
      );
    }
    if (statusCode == 413) {
      return StorageFailure(
        kind: StorageFailureKind.quotaExceeded,
        message: error.message,
        code: error.statusCode,
        cause: error,
      );
    }
    if (statusCode == 401 || statusCode == 403) {
      return AuthFailure(
        kind: statusCode == 401
            ? AuthFailureKind.unauthorized
            : AuthFailureKind.forbidden,
        message: error.message,
        code: error.statusCode,
        cause: error,
      );
    }
    return StorageFailure(
      kind: StorageFailureKind.uploadFailed,
      message: error.message,
      code: error.statusCode ?? 'storage_error',
      cause: error,
    );
  }

  AppFailure _mapFunctionException(FunctionException error) {
    return mapStatusCode(
      error.status,
      message: error.reasonPhrase ?? 'Edge function failed.',
      cause: error,
    );
  }
}
