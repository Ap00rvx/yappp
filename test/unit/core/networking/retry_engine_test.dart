import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/networking/request_manager/request_models.dart';
import 'package:yappp/core/networking/retry/retry_engine.dart';

class _FixedRandom implements Random {
  _FixedRandom(this.value);
  final double value;

  @override
  double nextDouble() => value;

  @override
  bool nextBool() => value >= 0.5;

  @override
  int nextInt(int max) => (value * max).floor().clamp(0, max - 1);
}

void main() {
  const readMeta = RequestMetadata(
    operationName: 'conversations.list',
    operationType: RequestOperationType.supabaseDb,
  );
  const nonIdempotentWriteMeta = RequestMetadata(
    operationName: 'unsafe.write',
    operationType: RequestOperationType.supabaseDb,
    isMutation: true,
  );
  const idempotentWriteMeta = RequestMetadata(
    operationName: 'messaging.sendMessage',
    operationType: RequestOperationType.supabaseDb,
    isMutation: true,
    idempotencyKey: 'msg-uuid-1',
  );

  group('RetryEngine', () {
    final engine = RetryEngine(random: _FixedRandom(0.5)); // zero jitter
    const config = RetryConfig(
      initialDelay: Duration(milliseconds: 500),
      maxDelay: Duration(seconds: 10),
    );

    test('retries 5xx and rate limit within attempt budget', () {
      const serverError = ServerFailure(message: 'boom', statusCode: 503);
      expect(
        engine.shouldRetry(
          failure: serverError,
          metadata: readMeta,
          config: config,
          attempt: 1,
          elapsed: Duration.zero,
          isCancelled: false,
        ),
        isTrue,
      );
      expect(
        engine.shouldRetry(
          failure: serverError,
          metadata: readMeta,
          config: config,
          attempt: 3,
          elapsed: Duration.zero,
          isCancelled: false,
        ),
        isFalse,
      );
      expect(
        engine.shouldRetry(
          failure: const RateLimitFailure(message: 'slow down'),
          metadata: readMeta,
          config: config,
          attempt: 1,
          elapsed: Duration.zero,
          isCancelled: false,
        ),
        isTrue,
      );
    });

    test('never retries offline, validation, auth, conflict, or cancelled', () {
      final nonRetryable = <AppFailure>[
        const NetworkFailure.offline(),
        const ValidationFailure(message: 'invalid'),
        const AuthFailure.unauthorized(),
        const AuthFailure.forbidden(),
        const ConflictFailure(message: 'duplicate'),
        const NotFoundFailure(message: 'missing'),
      ];

      for (final failure in nonRetryable) {
        expect(
          engine.shouldRetry(
            failure: failure,
            metadata: readMeta,
            config: config,
            attempt: 1,
            elapsed: Duration.zero,
            isCancelled: false,
          ),
          isFalse,
          reason: 'Expected ${failure.runtimeType} not to retry',
        );
      }

      expect(
        engine.shouldRetry(
          failure: const ServerFailure(message: 'boom', statusCode: 500),
          metadata: readMeta,
          config: config,
          attempt: 1,
          elapsed: Duration.zero,
          isCancelled: true,
        ),
        isFalse,
      );
    });

    test('retries mutation timeout only when idempotencyKey is present', () {
      expect(
        engine.shouldRetry(
          failure: const NetworkFailure.timeout(),
          metadata: nonIdempotentWriteMeta,
          config: config,
          attempt: 1,
          elapsed: Duration.zero,
          isCancelled: false,
        ),
        isFalse,
      );

      expect(
        engine.shouldRetry(
          failure: const NetworkFailure.timeout(),
          metadata: idempotentWriteMeta,
          config: config,
          attempt: 1,
          elapsed: Duration.zero,
          isCancelled: false,
        ),
        isTrue,
      );
    });

    test(
      'computes exponential backoff and respects Retry-After clamped to maxDelay',
      () {
        expect(
          engine.computeDelay(
            failure: const ServerFailure(message: 'err', statusCode: 500),
            config: config,
            attempt: 1,
          ),
          const Duration(milliseconds: 500),
        );
        expect(
          engine.computeDelay(
            failure: const ServerFailure(message: 'err', statusCode: 500),
            config: config,
            attempt: 2,
          ),
          const Duration(seconds: 1),
        );
        expect(
          engine.computeDelay(
            failure: const RateLimitFailure(
              message: '429',
              retryAfter: Duration(seconds: 45),
            ),
            config: config,
            attempt: 1,
          ),
          const Duration(seconds: 10),
        );
      },
    );
  });
}
