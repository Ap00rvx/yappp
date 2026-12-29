import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/dependency_injection.dart';
import '../core/constants/app_constants.dart';
import '../core/logging/app_logger.dart';
import 'lifecycle/app_lifecycle_observer.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget hosting the dark-first theme, router, and lifecycle observer.
class YapppApp extends StatefulWidget {
  const YapppApp({super.key, this.router});

  /// Optional router override for widget/integration tests.
  final GoRouter? router;

  @override
  State<YapppApp> createState() => _YapppAppState();
}

class _YapppAppState extends State<YapppApp> {
  late final GoRouter _router = widget.router ?? createAppRouter();
  late final AppLifecycleObserver _lifecycleObserver = AppLifecycleObserver(
    logger: sl<AppLogger>(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycleObserver.attach();
  }

  @override
  void dispose() {
    _lifecycleObserver.detach();
    if (widget.router == null) {
      _router.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: _router,
    );
  }
}
