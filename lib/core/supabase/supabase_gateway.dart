import 'package:supabase_flutter/supabase_flutter.dart';

import '../../bootstrap/environment.dart';
import '../logging/app_logger.dart';
import '../networking/request_manager/request_adapter.dart';
import '../storage/secure_storage.dart';
import 'supabase_local_storage.dart';

/// Single gateway owning Supabase initialization and client access.
///
/// Only `core/supabase/`, `core/networking/adapters/`, and `core/realtime/`
/// should access [client]. Never call `Supabase.instance.client` from widgets.
final class SupabaseGateway implements SessionRefresher {
  SupabaseGateway._(this._client, this._logger);

  final SupabaseClient _client;
  final AppLogger _logger;

  SupabaseClient get client => _client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  static Future<SupabaseGateway> initialize({
    required EnvironmentConfig environment,
    required SecureStorage secureStorage,
    required AppLogger logger,
  }) async {
    environment.validateForBackend();

    await Supabase.initialize(
      url: environment.supabaseUrl,
      publishableKey: environment.supabasePublishableKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSupabaseLocalStorage(secureStorage),
      ),
    );

    logger.info(
      'Initialized SupabaseGateway',
      tag: 'supabase',
      data: {'host': Uri.parse(environment.supabaseUrl).host},
    );

    return SupabaseGateway._(Supabase.instance.client, logger);
  }

  @override
  Future<bool> refreshSession() async {
    try {
      final response = await _client.auth.refreshSession();
      final ok = response.session != null;
      _logger.info(
        ok ? 'Session refreshed' : 'Session refresh returned empty session',
        tag: 'supabase',
      );
      return ok;
    } catch (error, stackTrace) {
      _logger.warning(
        'Session refresh failed',
        tag: 'supabase',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }
}
