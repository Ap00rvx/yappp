import '../../errors/app_failure.dart';

/// Strongly typed outcome returned by `RequestManager.execute`.
sealed class RequestResult<T> {
  const RequestResult({required this.requestId, required this.duration});

  final String requestId;
  final Duration duration;

  bool get isSuccess => this is RequestSuccess<T>;
  bool get isFailure => this is RequestFailure<T>;
  bool get isCancelled => this is RequestCancelled<T>;
}

final class RequestSuccess<T> extends RequestResult<T> {
  const RequestSuccess({
    required this.data,
    required super.requestId,
    required super.duration,
    this.attempts = 1,
    this.fromCache = false,
  });

  final T data;
  final int attempts;
  final bool fromCache;
}

final class RequestFailure<T> extends RequestResult<T> {
  const RequestFailure({
    required this.failure,
    required super.requestId,
    required super.duration,
    this.attempts = 1,
    this.queuedOffline = false,
  });

  final AppFailure failure;
  final int attempts;
  final bool queuedOffline;
}

final class RequestCancelled<T> extends RequestResult<T> {
  const RequestCancelled({
    required super.requestId,
    required super.duration,
    this.reason,
  });

  final String? reason;
}
