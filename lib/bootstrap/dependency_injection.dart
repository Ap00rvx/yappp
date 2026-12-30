import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/error_mapper.dart';
import '../core/logging/app_logger.dart';
import '../core/logging/crash_reporter.dart';
import '../core/logging/log_redactor.dart';
import '../core/logging/request_metrics.dart';
import '../core/networking/adapters/rest_http_adapter.dart';
import '../core/networking/adapters/supabase_adapters.dart';
import '../core/networking/connectivity/connectivity_monitor.dart';
import '../core/networking/request_manager/request_adapter.dart';
import '../core/networking/request_manager/request_manager_impl.dart';
import '../core/networking/request_queue/priority_request_queue.dart';
import '../core/networking/retry/retry_engine.dart';
import '../core/storage/secure_storage.dart';
import '../core/supabase/supabase_error_mapper.dart';
import '../core/supabase/supabase_gateway.dart';
import '../core/utils/clock.dart';
import '../core/utils/id_generator.dart';
import '../features/auth/data/datasources/auth_remote_datasource.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/bloc/auth_event.dart';
import 'environment.dart';

/// Single composition root for `yappp`.
///
/// Uses `get_it` for dependency injection (no Riverpod, no `package:provider`).
final GetIt sl = GetIt.instance;

/// Registers all core, networking, Supabase, and auth dependencies (Phases 1–3).
Future<void> configureDependencies({
  required EnvironmentConfig environment,
  CrashReporter crashReporter = const NoOpCrashReporter(),
  ConnectivityMonitor? connectivityMonitor,
  SecureStorage? secureStorage,
  SupabaseGateway? supabaseGateway,
  AuthRepository? authRepository,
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
    ..registerLazySingleton<SecureStorage>(
      () => secureStorage ?? FlutterSecureStorageImpl(),
    )
    ..registerLazySingleton<AppLogger>(
      () => AppLogger(
        minLevel: LogLevel.info,
        redactor: sl<LogRedactor>(),
        crashReporter: sl<CrashReporter>(),
      ),
    )
    ..registerLazySingleton<ErrorMapper>(SupabaseErrorMapper.new)
    ..registerLazySingleton<RequestMetrics>(RequestMetrics.new)
    ..registerLazySingleton<ConnectivityMonitor>(
      () => connectivityMonitor ?? DefaultConnectivityMonitor(),
      dispose: (monitor) => monitor.dispose(),
    )
    ..registerLazySingleton<PriorityRequestQueue>(PriorityRequestQueue.new)
    ..registerLazySingleton<RetryEngine>(RetryEngine.new);

  if (supabaseGateway != null) {
    sl.registerSingleton<SupabaseGateway>(supabaseGateway);
  }

  sl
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
        sessionRefresher:
            sessionRefresher ??
            (sl.isRegistered<SupabaseGateway>() ? sl<SupabaseGateway>() : null),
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

  if (sl.isRegistered<SupabaseGateway>()) {
    sl
      ..registerLazySingleton<SupabaseDbAdapter>(
        () => SupabaseDbAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<SupabaseAuthAdapter>(
        () => SupabaseAuthAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<SupabaseStorageAdapter>(
        () => SupabaseStorageAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      )
      ..registerLazySingleton<SupabaseEdgeAdapter>(
        () => SupabaseEdgeAdapter(
          gateway: sl<SupabaseGateway>(),
          requestManager: sl<RequestManager>(),
        ),
      );
  }

  if (authRepository != null) {
    sl.registerSingleton<AuthRepository>(authRepository);
  } else if (sl.isRegistered<SupabaseGateway>()) {
    sl.registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        AuthRemoteDataSource(
          gateway: sl<SupabaseGateway>(),
          authAdapter: sl<SupabaseAuthAdapter>(),
          environment: sl<EnvironmentConfig>(),
        ),
      ),
    );
  }

  if (sl.isRegistered<AuthRepository>()) {
    sl.registerLazySingleton<AuthBloc>(
      () =>
          AuthBloc(repository: sl<AuthRepository>())
            ..add(const AuthSubscriptionRequested()),
      dispose: (bloc) => bloc.close(),
    );
  }
}
