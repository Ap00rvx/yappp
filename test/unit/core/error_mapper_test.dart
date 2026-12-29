import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/errors/error_mapper.dart';
import 'package:yappp/core/errors/failure_message_mapper.dart';

void main() {
  const mapper = ErrorMapper();

  group('ErrorMapper', () {
    test('returns existing AppFailure unchanged', () {
      const failure = NetworkFailure.offline();
      expect(mapper.map(failure), same(failure));
    });

    test('maps TimeoutException to retryable NetworkFailure', () {
      final failure = mapper.map(TimeoutException('timed out'));
      expect(failure, isA<NetworkFailure>());
      expect(failure.isRetryable, isTrue);
      expect((failure as NetworkFailure).kind, NetworkFailureKind.timeout);
    });

    test('maps SocketException to retryable NetworkFailure', () {
      final failure = mapper.map(const SocketException('unreachable'));
      expect(failure, isA<NetworkFailure>());
      expect(failure.isRetryable, isTrue);
    });

    test('maps FormatException to non-retryable ValidationFailure', () {
      final failure = mapper.map(const FormatException('bad format'));
      expect(failure, isA<ValidationFailure>());
      expect(failure.isRetryable, isFalse);
    });

    test('maps HTTP status codes consistently', () {
      expect(mapper.mapStatusCode(400), isA<ValidationFailure>());
      expect(mapper.mapStatusCode(401), isA<AuthFailure>());
      expect(mapper.mapStatusCode(403), isA<AuthFailure>());
      expect(mapper.mapStatusCode(404), isA<NotFoundFailure>());
      expect(mapper.mapStatusCode(409), isA<ConflictFailure>());
      expect(
        mapper.mapStatusCode(429, retryAfter: const Duration(seconds: 5)),
        isA<RateLimitFailure>(),
      );
      expect(mapper.mapStatusCode(503).isRetryable, isTrue);
    });
  });

  group('FailureMessageMapper', () {
    test('never leaks raw server error messages', () {
      const failure = ServerFailure(
        message: 'relation "secret_table" does not exist',
        statusCode: 500,
      );
      final userMessage = FailureMessageMapper.toUserMessage(failure);
      expect(userMessage, isNot(contains('secret_table')));
    });
  });
}
