import 'dart:async';

import 'package:flutter/foundation.dart';

/// Adapts any [Stream] (such as `AuthBloc.stream`) into a [ChangeNotifier]
/// for GoRouter's `refreshListenable`.
final class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<Object?> stream) {
    notifyListeners();
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
