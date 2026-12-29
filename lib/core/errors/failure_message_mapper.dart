import 'app_failure.dart';

/// Converts technical [AppFailure] instances into user-safe messages at the
/// presentation boundary. Never exposes raw stack traces or backend internals.
final class FailureMessageMapper {
  const FailureMessageMapper._();

  static String toUserMessage(AppFailure failure) {
    return switch (failure) {
      NetworkFailure(:final kind) => switch (kind) {
        NetworkFailureKind.offline =>
          "You're offline. We'll reconnect when you're back online.",
        NetworkFailureKind.timeout => 'That took too long. Please try again.',
        NetworkFailureKind.serverUnreachable =>
          "Can't reach yappp right now. Please try again shortly.",
      },
      AuthFailure(:final kind) => switch (kind) {
        AuthFailureKind.invalidCredentials =>
          'Incorrect email or password. Please try again.',
        AuthFailureKind.sessionExpired =>
          'Your session expired. Please sign in again.',
        AuthFailureKind.unauthorized => 'Please sign in to continue.',
        AuthFailureKind.forbidden => "You don't have permission to do that.",
      },
      ValidationFailure(:final message) =>
        message.isNotEmpty ? message : 'Please check your input and try again.',
      RateLimitFailure() =>
        'Too many attempts. Please wait a moment and try again.',
      ConflictFailure() =>
        'This item was updated elsewhere. Refresh and try again.',
      NotFoundFailure() => "We couldn't find what you were looking for.",
      ServerFailure() =>
        'Something went wrong on our side. Please try again shortly.',
      StorageFailure(:final kind) => switch (kind) {
        StorageFailureKind.quotaExceeded =>
          'Storage limit reached. Remove old media and try again.',
        StorageFailureKind.uploadFailed =>
          'Upload failed. Please check your connection and retry.',
        StorageFailureKind.notFound => 'That file is no longer available.',
      },
      UnexpectedFailure() => 'Something went wrong. Please try again.',
    };
  }
}
