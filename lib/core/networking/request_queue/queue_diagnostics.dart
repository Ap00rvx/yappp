import '../request_manager/request_models.dart';

/// Read-only snapshot of `PriorityRequestQueue` state for logs and diagnostics.
final class QueueDiagnostics {
  const QueueDiagnostics({
    required this.runningCount,
    required this.queuedByPriority,
    required this.pausedPriorities,
    required this.maxConcurrent,
    required this.maxLowConcurrent,
  });

  final int runningCount;
  final Map<RequestPriority, int> queuedByPriority;
  final Set<RequestPriority> pausedPriorities;
  final int maxConcurrent;
  final int maxLowConcurrent;

  int get totalQueued =>
      queuedByPriority.values.fold(0, (sum, count) => sum + count);
}
