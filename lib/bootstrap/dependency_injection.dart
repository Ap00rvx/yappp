import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/error_mapper.dart';
import '../core/logging/app_logger.dart';
import '../core/logging/crash_reporter.dart';
import '../core/logging/log_redactor.dart';
import '../core/logging/request_metrics.dart';
import '../core/networking/adapters/rest_http_adapter.dart';
import '../core/networking/connectivity/connectivity_monitor.dart';
import '../core/networking/request_manager/request_adapter.dart';
import '../core/networking/request_manager/request_manager_impl.dart';
import '../core/networking/request_queue/priority_request_queue.dart';
import '../core/networking/retry/retry_engine.dart';
import '../core/utils/clock.dart';
import '../core/utils/id_generator.dart';
import 'environment.dart';

/// Single composition root for `yappp`.
///
/// Uses `get_it` for dependency injection (no Riverpod, no `package:provider`).
/// Feature BLoCs and repositories are registered here as phases progress.
final GetIt sl = GetIt.instance;

/// Registers all core and networking dependencies (Phases 1–2).
///
/// Passing [reset] as `true` is useful in integration/widget tests.
Future<void> configureDependencies({
  required EnvironmentConfig environment,
  CrashReporter crashReporter = const NoOpCrashReporter(),
  ConnectivityMonitor? connectivityMonitor,
  SessionRefresher? sessionRefresher,
  bool reset = false,
}) async {
  if (reset) {
    await sl.reset();
  }

  sl
    ..registerSingleton<EnvironmentConfig>(environment)
    ..registerLazySingleton<Clock>(SystemClock.new)
    ..registerLazySingleton<IdGenerator>(UuidV7Generator.new)
    ..registerLazySingleton<LogRedactor>(LogRedactor.new)
    ..registerSingleton<CrashReporter>(crashReporter)
    ..registerLazySingleton<AppLogger>(
      () => AppLogger(
        minLevel: LogLevel.info,
        redactor: sl<LogRedactor>(),
        crashReporter: sl<CrashReporter>(),
      ),
    )
    ..registerLazySingleton<ErrorMapper>(ErrorMapper.new)
    ..registerLazySingleton<RequestMetrics>(RequestMetrics.new)
    ..registerLazySingleton<ConnectivityMonitor>(
      () => connectivityMonitor ?? DefaultConnectivityMonitor(),
      dispose: (monitor) => monitor.dispose(),
    )
    ..registerLazySingleton<PriorityRequestQueue>(PriorityRequestQueue.new)
    ..registerLazySingleton<RetryEngine>(RetryEngine.new)
    ..registerLazySingleton<RequestManager>(
      () => DefaultRequestManager(
        queue: sl<PriorityRequestQueue>(),
        retryEngine: sl<RetryEngine>(),
        connectivityMonitor: sl<ConnectivityMonitor>(),
        logger: sl<AppLogger>(),
        metrics: sl<RequestMetrics>(),
        idGenerator: sl<IdGenerator>(),
        clock: sl<Clock>(),
        errorMapper: sl<ErrorMapper>(),
        sessionRefresher: sessionRefresher,
      ),
    )
    ..registerLazySingleton<RestHttpAdapter>(
      () => RestHttpAdapter(
        dio: Dio(
          BaseOptions(
            baseUrl: environment.apiBaseUrl,
            connectTimeout: AppConstants.defaultRequestTimeout,
            receiveTimeout: AppConstants.defaultRequestTimeout,
            sendTimeout: AppConstants.defaultRequestTimeout,
          ),
        ),
        errorMapper: sl<ErrorMapper>(),
      ),
    );
}
