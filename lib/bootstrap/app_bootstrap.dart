import 'dart:async';
import 'dart:ui';

import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../core/logging/app_bloc_observer.dart';
import '../core/logging/app_logger.dart';
import 'dependency_injection.dart';
import 'environment.dart';

/// Bootstraps bindings, environment, DI, logging, and global error handlers.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final environment = EnvironmentConfig.fromDefines();

  await configureDependencies(environment: environment);

  final logger = sl<AppLogger>();
  Bloc.observer = AppBlocObserver(logger);

  FlutterError.onError = (details) {
    logger.error(
      'Flutter framework error',
      tag: 'flutter',
      error: details.exception,
      stackTrace: details.stack,
    );
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    logger.critical(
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

  logger.info(
    'Bootstrapped yappp',
    tag: 'bootstrap',
    data: {
      'env': environment.environment.name,
      'hasSupabaseConfig': environment.hasSupabaseConfig,
    },
  );

  runApp(const YapppApp());
}
