/// Immutable snapshot of request performance and reliability counters.
final class RequestMetricsSnapshot {
  const RequestMetricsSnapshot({
    required this.totalRequests,
    required this.succeededCount,
    required this.failedCount,
    required this.cancelledCount,
    required this.deduplicatedCount,
    required this.retryCount,
    required this.averageDurationMs,
  });

  final int totalRequests;
  final int succeededCount;
  final int failedCount;
  final int cancelledCount;
  final int deduplicatedCount;
  final int retryCount;
  final double averageDurationMs;
}

/// Lightweight in-memory metrics collector for `RequestManager`.
final class RequestMetrics {
  int _total = 0;
  int _succeeded = 0;
  int _failed = 0;
  int _cancelled = 0;
  int _deduplicated = 0;
  int _retries = 0;
  int _totalDurationMs = 0;

  void recordStart() => _total++;
  void recordDeduplicated() => _deduplicated++;
  void recordRetry() => _retries++;

  void recordSuccess(Duration duration) {
    _succeeded++;
    _totalDurationMs += duration.inMilliseconds;
  }

  void recordFailure(Duration duration) {
    _failed++;
    _totalDurationMs += duration.inMilliseconds;
  }

  void recordCancelled(Duration duration) {
    _cancelled++;
    _totalDurationMs += duration.inMilliseconds;
  }

  RequestMetricsSnapshot snapshot() {
    final completed = _succeeded + _failed + _cancelled;
    final avg = completed == 0 ? 0.0 : _totalDurationMs / completed;

    return RequestMetricsSnapshot(
      totalRequests: _total,
      succeededCount: _succeeded,
      failedCount: _failed,
      cancelledCount: _cancelled,
      deduplicatedCount: _deduplicated,
      retryCount: _retries,
      averageDurationMs: avg,
    );
  }
}
