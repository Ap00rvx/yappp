import 'package:get_it/get_it.dart';

import '../core/errors/error_mapper.dart';
import '../core/logging/app_logger.dart';
import '../core/logging/crash_reporter.dart';
import '../core/logging/log_redactor.dart';
import '../core/utils/clock.dart';
import '../core/utils/id_generator.dart';
import 'environment.dart';

/// Single composition root for `yappp`.
///
/// Uses `get_it` for dependency injection (no Riverpod, no `package:provider`).
/// Feature BLoCs and repositories are registered here as phases progress.
final GetIt sl = GetIt.instance;

/// Registers all core dependencies for Phase 1.
///
/// Passing [reset] as `true` is useful in integration/widget tests.
Future<void> configureDependencies({
  required EnvironmentConfig environment,
  CrashReporter crashReporter = const NoOpCrashReporter(),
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
    ..registerLazySingleton<ErrorMapper>(ErrorMapper.new);
}
