import 'package:bloc/bloc.dart';

import '../logging/app_logger.dart';

/// Observes BLoC transitions and errors without logging sensitive state bodies.
final class AppBlocObserver extends BlocObserver {
  AppBlocObserver(this._logger);

  final AppLogger _logger;

  @override
  void onCreate(BlocBase<dynamic> bloc) {
    super.onCreate(bloc);
    _logger.debug('Created ${bloc.runtimeType}', tag: 'bloc');
  }

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    _logger.debug('${bloc.runtimeType} ← ${event.runtimeType}', tag: 'bloc');
  }

  @override
  void onTransition(
    Bloc<dynamic, dynamic> bloc,
    Transition<dynamic, dynamic> transition,
  ) {
    super.onTransition(bloc, transition);
    _logger.debug(
      '${bloc.runtimeType}: ${transition.currentState.runtimeType} '
      '→ ${transition.nextState.runtimeType}',
      tag: 'bloc',
    );
  }

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    _logger.error(
      'Unhandled error in ${bloc.runtimeType}',
      tag: 'bloc',
      error: error,
      stackTrace: stackTrace,
    );
    super.onError(bloc, error, stackTrace);
  }

  @override
  void onClose(BlocBase<dynamic> bloc) {
    _logger.debug('Closed ${bloc.runtimeType}', tag: 'bloc');
    super.onClose(bloc);
  }
}
