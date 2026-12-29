import 'package:flutter/widgets.dart';

import '../../core/logging/app_logger.dart';

/// Observes application lifecycle transitions so Phase 2–5 infrastructure
/// (queue lanes, `RealtimeManager`, `SyncEngine`) can react consistently.
final class AppLifecycleObserver extends WidgetsBindingObserver {
  AppLifecycleObserver({
    required AppLogger logger,
    this.onResumed,
    this.onPaused,
    this.onDetached,
  }) : _logger = logger;

  final AppLogger _logger;
  final VoidCallback? onResumed;
  final VoidCallback? onPaused;
  final VoidCallback? onDetached;

  void attach() {
    WidgetsBinding.instance.addObserver(this);
  }

  void detach() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _logger.info('Lifecycle changed to ${state.name}', tag: 'lifecycle');

    switch (state) {
      case AppLifecycleState.resumed:
        onResumed?.call();
      case AppLifecycleState.paused:
        onPaused?.call();
      case AppLifecycleState.detached:
        onDetached?.call();
      case AppLifecycleState.inactive || AppLifecycleState.hidden:
        break;
    }
  }
}
