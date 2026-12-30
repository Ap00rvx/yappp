import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/dependency_injection.dart';
import '../core/constants/app_constants.dart';
import '../core/logging/app_logger.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import 'lifecycle/app_lifecycle_observer.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget hosting the dark-first theme, root [AuthBloc], router, and
/// lifecycle observer.
class YapppApp extends StatefulWidget {
  const YapppApp({super.key, this.router, this.authBloc});

  final GoRouter? router;
  final AuthBloc? authBloc;

  @override
  State<YapppApp> createState() => _YapppAppState();
}

class _YapppAppState extends State<YapppApp> {
  late final AuthBloc _authBloc = widget.authBloc ?? sl<AuthBloc>();
  late final GoRouter _router =
      widget.router ?? createAppRouter(authBloc: _authBloc);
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
    return BlocProvider<AuthBloc>.value(
      value: _authBloc,
      child: MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.light(),
        themeMode: ThemeMode.light,
        routerConfig: _router,
      ),
    );
  }
}
