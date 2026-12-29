/// Abstraction for production crash and error reporting (e.g., Sentry in Phase 6).
abstract interface class CrashReporter {
  Future<void> recordError(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    Map<String, Object?> metadata = const <String, Object?>{},
    bool fatal = false,
  });

  Future<void> addBreadcrumb(
    String message, {
    String category = 'app',
    Map<String, Object?> data = const <String, Object?>{},
  });
}

/// Default no-op implementation used in dev/tests until Phase 6 wiring.
final class NoOpCrashReporter implements CrashReporter {
  const NoOpCrashReporter();

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    Map<String, Object?> metadata = const <String, Object?>{},
    bool fatal = false,
  }) async {}

  @override
  Future<void> addBreadcrumb(
    String message, {
    String category = 'app',
    Map<String, Object?> data = const <String, Object?>{},
  }) async {}
}
