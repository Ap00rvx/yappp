import 'dart:async';
import 'dart:ui';

import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../core/logging/app_bloc_observer.dart';
import '../core/logging/app_logger.dart';
import '../core/storage/secure_storage.dart';
import '../core/supabase/supabase_gateway.dart';
import 'dependency_injection.dart';
import 'environment.dart';

/// Bootstraps bindings, environment, Supabase, DI, logging, and error hooks.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final environment = EnvironmentConfig.fromDefines(requireBackendKeys: true);
  final logger = AppLogger(minLevel: LogLevel.info);
  final secureStorage = FlutterSecureStorageImpl();

  final supabaseGateway = await SupabaseGateway.initialize(
    environment: environment,
    secureStorage: secureStorage,
    logger: logger,
  );

  await configureDependencies(
    environment: environment,
    secureStorage: secureStorage,
    supabaseGateway: supabaseGateway,
  );

  Bloc.observer = AppBlocObserver(sl<AppLogger>());

  FlutterError.onError = (details) {
    sl<AppLogger>().error(
      'Flutter framework error',
      tag: 'flutter',
      error: details.exception,
      stackTrace: details.stack,
    );
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    sl<AppLogger>().critical(
      'Uncaught platform error',
      tag: 'platform',
      error: error,
      stackTrace: stackTrace,
    );
    return true;
  };

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF07070B),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  sl<AppLogger>().info(
    'Bootstrapped yappp',
    tag: 'bootstrap',
    data: {'env': environment.environment.name},
  );

  runApp(const YapppApp());
}
