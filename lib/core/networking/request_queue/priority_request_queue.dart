import 'dart:async';
import 'dart:collection';

import '../request_manager/request_cancel_token.dart';
import '../request_manager/request_models.dart';
import 'queue_diagnostics.dart';

/// Exception thrown internally when a queued task is cancelled before execution.
final class QueuedTaskCancelledException implements Exception {
  const QueuedTaskCancelledException([this.reason]);
  final String? reason;
}

final class _QueuedTask<T> {
  _QueuedTask({
    required this.priority,
    required this.cancelToken,
    required this.run,
    required this.completer,
  });

  final RequestPriority priority;
  final RequestCancelToken cancelToken;
  final Future<T> Function() run;
  final Completer<T> completer;
  bool removed = false;
}

/// 4-lane priority FIFO scheduler with concurrency limits and pause/resume.
///
/// - `critical` requests can claim one reserved emergency slot above
///   [maxConcurrent] so auth/session work is never blocked by traffic.
/// - `low` requests are capped at [maxLowConcurrent] so background sync never
///   starves user actions.
final class PriorityRequestQueue {
  PriorityRequestQueue({this.maxConcurrent = 6, this.maxLowConcurrent = 2})
    : assert(maxConcurrent >= 1, 'maxConcurrent must be >= 1'),
      assert(maxLowConcurrent >= 1, 'maxLowConcurrent must be >= 1');

  final int maxConcurrent;
  final int maxLowConcurrent;

  final Map<RequestPriority, Queue<_QueuedTask<dynamic>>> _lanes = {
    for (final p in RequestPriority.values) p: Queue<_QueuedTask<dynamic>>(),
  };
  final Set<RequestPriority> _paused = <RequestPriority>{};

  int _runningCount = 0;
  int _runningLowCount = 0;

  QueueDiagnostics get diagnostics => QueueDiagnostics(
    runningCount: _runningCount,
    queuedByPriority: {
      for (final entry in _lanes.entries) entry.key: entry.value.length,
    },
    pausedPriorities: Set<RequestPriority>.unmodifiable(_paused),
    maxConcurrent: maxConcurrent,
    maxLowConcurrent: maxLowConcurrent,
  );

  Future<T> enqueue<T>({
    required RequestPriority priority,
    required RequestCancelToken cancelToken,
    required Future<T> Function() run,
  }) {
    if (cancelToken.isCancelled) {
      return Future<T>.error(QueuedTaskCancelledException(cancelToken.reason));
    }

    final completer = Completer<T>();
    final task = _QueuedTask<T>(
      priority: priority,
      cancelToken: cancelToken,
      run: run,
      completer: completer,
    );

    cancelToken.onCancel(() {
      if (!task.removed && !task.completer.isCompleted) {
        task.removed = true;
        _lanes[priority]!.remove(task);
        task.completer.completeError(
          QueuedTaskCancelledException(cancelToken.reason),
        );
      }
    });

    _lanes[priority]!.addLast(task);
    _drain();
    return completer.future;
  }

  void pause(RequestPriority priority) {
    _paused.add(priority);
  }

  void resume(RequestPriority priority) {
    if (_paused.remove(priority)) {
      _drain();
    }
  }

  void _drain() {
    while (true) {
      final next = _pickNextTask();
      if (next == null) return;

      next.removed = true;
      if (next.cancelToken.isCancelled) {
        if (!next.completer.isCompleted) {
          next.completer.completeError(
            QueuedTaskCancelledException(next.cancelToken.reason),
          );
        }
        continue;
      }

      _runningCount++;
      if (next.priority == RequestPriority.low) {
        _runningLowCount++;
      }

      unawaited(_executeTask(next));
    }
  }

  _QueuedTask<dynamic>? _pickNextTask() {
    // Critical can use a single reserved emergency slot above maxConcurrent.
    final criticalLane = _lanes[RequestPriority.critical]!;
    if (!_paused.contains(RequestPriority.critical) &&
        criticalLane.isNotEmpty &&
        _runningCount < maxConcurrent + 1) {
      return criticalLane.removeFirst();
    }

    if (_runningCount >= maxConcurrent) return null;

    for (final priority in const [
      RequestPriority.high,
      RequestPriority.normal,
      RequestPriority.low,
    ]) {
      if (_paused.contains(priority)) continue;
      if (priority == RequestPriority.low &&
          _runningLowCount >= maxLowConcurrent) {
        continue;
      }
      final lane = _lanes[priority]!;
      if (lane.isNotEmpty) {
        return lane.removeFirst();
      }
    }

    return null;
  }

  Future<void> _executeTask(_QueuedTask<dynamic> task) async {
    try {
      final result = await task.run();
      if (!task.completer.isCompleted) {
        task.completer.complete(result);
      }
    } catch (error, stackTrace) {
      if (!task.completer.isCompleted) {
        task.completer.completeError(error, stackTrace);
      }
    } finally {
      _runningCount--;
      if (task.priority == RequestPriority.low) {
        _runningLowCount--;
      }
      _drain();
    }
  }
}
