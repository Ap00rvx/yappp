import 'dart:async';
import 'dart:developer' as developer;

import 'crash_reporter.dart';
import 'log_redactor.dart';

enum LogLevel {
  debug(100, 'DEBUG'),
  info(200, 'INFO'),
  warning(300, 'WARN'),
  error(400, 'ERROR'),
  critical(500, 'CRITICAL');

  const LogLevel(this.severity, this.label);

  final int severity;
  final String label;
}

/// Centralized structured logger with automatic redaction and crash-report hook.
final class AppLogger {
  AppLogger({
    LogLevel minLevel = LogLevel.debug,
    LogRedactor redactor = const LogRedactor(),
    CrashReporter crashReporter = const NoOpCrashReporter(),
    void Function(String line)? sink,
  }) : _minLevel = minLevel,
       _redactor = redactor,
       _crashReporter = crashReporter,
       _sink = sink;

  final LogLevel _minLevel;
  final LogRedactor _redactor;
  final CrashReporter _crashReporter;
  final void Function(String line)? _sink;

  void debug(
    String message, {
    String tag = 'app',
    Map<String, Object?> data = const <String, Object?>{},
  }) {
    _log(LogLevel.debug, message, tag: tag, data: data);
  }

  void info(
    String message, {
    String tag = 'app',
    Map<String, Object?> data = const <String, Object?>{},
  }) {
    _log(LogLevel.info, message, tag: tag, data: data);
  }

  void warning(
    String message, {
    String tag = 'app',
    Map<String, Object?> data = const <String, Object?>{},
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      LogLevel.warning,
      message,
      tag: tag,
      data: data,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void error(
    String message, {
    String tag = 'app',
    Map<String, Object?> data = const <String, Object?>{},
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      LogLevel.error,
      message,
      tag: tag,
      data: data,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void critical(
    String message, {
    String tag = 'app',
    Map<String, Object?> data = const <String, Object?>{},
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      LogLevel.critical,
      message,
      tag: tag,
      data: data,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void _log(
    LogLevel level,
    String message, {
    required String tag,
    required Map<String, Object?> data,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (level.severity < _minLevel.severity) return;

    final safeMessage = _redactor.redactText(message);
    final safeData = data.isEmpty
        ? const <String, Object?>{}
        : _redactor.redactMap(data);
    final suffix = safeData.isEmpty ? '' : ' | $safeData';
    final formatted = '[${level.label}][$tag] $safeMessage$suffix';

    if (_sink != null) {
      _sink(formatted);
    } else {
      developer.log(
        formatted,
        name: tag,
        level: level.severity,
        error: error,
        stackTrace: stackTrace,
      );
    }

    if (level == LogLevel.error || level == LogLevel.critical) {
      unawaited(
        _crashReporter.recordError(
          error ?? StateError(safeMessage),
          stackTrace,
          context: '$tag: $safeMessage',
          metadata: safeData,
          fatal: level == LogLevel.critical,
        ),
      );
    } else if (level.severity >= LogLevel.info.severity) {
      unawaited(
        _crashReporter.addBreadcrumb(
          safeMessage,
          category: tag,
          data: safeData,
        ),
      );
    }
  }
}
