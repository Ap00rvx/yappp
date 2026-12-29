import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/networking/request_manager/request_cancel_token.dart';
import 'package:yappp/core/networking/request_manager/request_models.dart';
import 'package:yappp/core/networking/request_queue/priority_request_queue.dart';

void main() {
  group('PriorityRequestQueue', () {
    test(
      'drains higher priority lanes before lower lanes with FIFO inside lane',
      () async {
        final queue = PriorityRequestQueue(maxConcurrent: 1);
        final order = <String>[];
        final blocker = Completer<void>();

        // Hold the single slot while we enqueue different priorities.
        final first = queue.enqueue<void>(
          priority: RequestPriority.normal,
          cancelToken: RequestCancelToken(),
          run: () async {
            order.add('blocker');
            await blocker.future;
          },
        );

        final low = queue.enqueue<void>(
          priority: RequestPriority.low,
          cancelToken: RequestCancelToken(),
          run: () async => order.add('low'),
        );
        final normal1 = queue.enqueue<void>(
          priority: RequestPriority.normal,
          cancelToken: RequestCancelToken(),
          run: () async => order.add('normal-1'),
        );
        final normal2 = queue.enqueue<void>(
          priority: RequestPriority.normal,
          cancelToken: RequestCancelToken(),
          run: () async => order.add('normal-2'),
        );
        final high = queue.enqueue<void>(
          priority: RequestPriority.high,
          cancelToken: RequestCancelToken(),
          run: () async => order.add('high'),
        );

        blocker.complete();
        await Future.wait([first, low, normal1, normal2, high]);

        expect(order, ['blocker', 'high', 'normal-1', 'normal-2', 'low']);
      },
    );

    test(
      'critical lane uses reserved emergency slot when cap is full',
      () async {
        final queue = PriorityRequestQueue(maxConcurrent: 1);
        final blocker = Completer<void>();
        var criticalRanWhileBlocked = false;

        final normal = queue.enqueue<void>(
          priority: RequestPriority.normal,
          cancelToken: RequestCancelToken(),
          run: () => blocker.future,
        );

        final critical = queue.enqueue<void>(
          priority: RequestPriority.critical,
          cancelToken: RequestCancelToken(),
          run: () async {
            criticalRanWhileBlocked = true;
          },
        );

        await critical;
        expect(criticalRanWhileBlocked, isTrue);

        blocker.complete();
        await normal;
      },
    );

    test('pause and resume control lane execution', () async {
      final queue = PriorityRequestQueue(maxConcurrent: 2);
      final executed = <String>[];

      queue.pause(RequestPriority.low);

      final low = queue.enqueue<void>(
        priority: RequestPriority.low,
        cancelToken: RequestCancelToken(),
        run: () async => executed.add('low'),
      );
      final high = queue.enqueue<void>(
        priority: RequestPriority.high,
        cancelToken: RequestCancelToken(),
        run: () async => executed.add('high'),
      );

      await high;
      expect(executed, ['high']);
      expect(queue.diagnostics.queuedByPriority[RequestPriority.low], 1);

      queue.resume(RequestPriority.low);
      await low;
      expect(executed, ['high', 'low']);
    });

    test('cancels queued task before execution', () async {
      final queue = PriorityRequestQueue(maxConcurrent: 1);
      final blocker = Completer<void>();
      var cancelledRan = false;

      final first = queue.enqueue<void>(
        priority: RequestPriority.normal,
        cancelToken: RequestCancelToken(),
        run: () => blocker.future,
      );

      final cancelToken = RequestCancelToken();
      final queued = queue.enqueue<void>(
        priority: RequestPriority.normal,
        cancelToken: cancelToken,
        run: () async {
          cancelledRan = true;
        },
      );

      cancelToken.cancel('user_navigated_away');
      await expectLater(queued, throwsA(isA<QueuedTaskCancelledException>()));

      blocker.complete();
      await first;
      expect(cancelledRan, isFalse);
    });
  });
}
