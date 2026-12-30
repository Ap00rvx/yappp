import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/supabase/supabase_error_mapper.dart';

void main() {
  const mapper = SupabaseErrorMapper();

  group('SupabaseErrorMapper', () {
    test('maps invalid credentials AuthException', () {
      final failure = mapper.map(
        const AuthException(
          'Invalid login credentials',
          statusCode: '400',
          code: 'invalid_credentials',
        ),
      );
      expect(failure, isA<AuthFailure>());
      expect((failure as AuthFailure).kind, AuthFailureKind.invalidCredentials);
    });

    test('maps 429 AuthException to retryable RateLimitFailure', () {
      final failure = mapper.map(
        const AuthException('Too many requests', statusCode: '429'),
      );
      expect(failure, isA<RateLimitFailure>());
      expect(failure.isRetryable, isTrue);
    });

    test('maps PostgrestException codes accurately', () {
      expect(
        mapper.map(
          const PostgrestException(message: 'duplicate', code: '23505'),
        ),
        isA<ConflictFailure>(),
      );
      expect(
        mapper.map(
          const PostgrestException(message: 'rls denied', code: '42501'),
        ),
        isA<AuthFailure>(),
      );
      expect(
        mapper.map(
          const PostgrestException(message: 'not found', code: 'PGRST116'),
        ),
        isA<NotFoundFailure>(),
      );
    });

    test('maps StorageException status codes', () {
      final notFound = mapper.map(
        const StorageException('missing', statusCode: '404'),
      );
      expect(notFound, isA<StorageFailure>());
      expect((notFound as StorageFailure).kind, StorageFailureKind.notFound);

      final tooLarge = mapper.map(
        const StorageException('too large', statusCode: '413'),
      );
      expect(tooLarge, isA<StorageFailure>());
      expect(
        (tooLarge as StorageFailure).kind,
        StorageFailureKind.quotaExceeded,
      );
    });

    test('maps FunctionException using HTTP status code', () {
      final failure = mapper.map(
        const FunctionException(status: 503, reasonPhrase: 'Unavailable'),
      );
      expect(failure, isA<ServerFailure>());
      expect(failure.isRetryable, isTrue);
    });
  });
}
