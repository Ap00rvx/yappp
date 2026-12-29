/// Cooperative cancellation token shared with `RequestManager` and adapters.
final class RequestCancelToken {
  bool _isCancelled = false;
  String? _reason;
  final List<void Function()> _listeners = <void Function()>[];

  bool get isCancelled => _isCancelled;
  String? get reason => _reason;

  void onCancel(void Function() listener) {
    if (_isCancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }

  void cancel([String? reason]) {
    if (_isCancelled) return;
    _isCancelled = true;
    _reason = reason;
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
    _listeners.clear();
  }
}
