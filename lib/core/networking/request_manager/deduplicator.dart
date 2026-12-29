import 'request_result.dart';

/// Coalesces identical in-flight requests keyed by a caller-supplied dedupe key.
final class InFlightDeduplicator {
  final Map<String, Future<Object?>> _inFlight = <String, Future<Object?>>{};

  int get activeCount => _inFlight.length;

  /// Returns an existing in-flight future if [key] matches, otherwise runs
  /// [factory] and removes the entry when it completes.
  Future<RequestResult<T>> run<T>({
    required String key,
    required Future<RequestResult<T>> Function() factory,
    void Function()? onDeduplicated,
  }) {
    final existing = _inFlight[key];
    if (existing != null) {
      onDeduplicated?.call();
      return existing.then((value) => value! as RequestResult<T>);
    }

    late final Future<RequestResult<T>> future;
    future = factory().whenComplete(() {
      if (identical(_inFlight[key], future)) {
        _inFlight.remove(key);
      }
    });

    _inFlight[key] = future;
    return future;
  }
}
