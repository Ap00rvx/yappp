import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../../bootstrap/environment.dart';
import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_gateway.dart';
import '../../domain/entities/auth_user.dart';

/// Remote data source delegating all Auth calls through [SupabaseAuthAdapter].
final class AuthRemoteDataSource {
  const AuthRemoteDataSource({
    required SupabaseGateway gateway,
    required SupabaseAuthAdapter authAdapter,
    required EnvironmentConfig environment,
  }) : _gateway = gateway,
       _authAdapter = authAdapter,
       _environment = environment;

  final SupabaseGateway _gateway;
  final SupabaseAuthAdapter _authAdapter;
  final EnvironmentConfig _environment;

  AuthUser? get currentUser {
    final user = _gateway.currentUser;
    return user == null ? null : _mapUser(user);
  }

  Stream<AuthUser?> get authStateChanges =>
      _gateway.authStateChanges.map((state) {
        final user = state.session?.user;
        return user == null ? null : _mapUser(user);
      });

  Future<RequestResult<AuthUser>> signInWithPassword({
    required String email,
    required String password,
  }) {
    return _authAdapter.run<AuthUser>(
      operationName: 'auth.signInWithPassword',
      operation: (auth) async {
        final response = await auth.signInWithPassword(
          email: email,
          password: password,
        );
        final user = response.user;
        if (user == null) {
          throw const AuthException(
            'Unable to sign in. Please try again.',
            code: 'empty_user',
          );
        }
        return _mapUser(user);
      },
    );
  }

  Future<RequestResult<AuthUser?>> signUpWithPassword({
    required String email,
    required String password,
    String? displayName,
  }) {
    return _authAdapter.run<AuthUser?>(
      operationName: 'auth.signUpWithPassword',
      operation: (auth) async {
        final response = await auth.signUp(
          email: email,
          password: password,
          data: displayName == null || displayName.trim().isEmpty
              ? null
              : {'display_name': displayName.trim()},
          emailRedirectTo: _environment.authRedirectUrl,
        );
        // When email confirmation is enabled, session is null until verified.
        final user = response.session?.user;
        return user == null ? null : _mapUser(user);
      },
    );
  }

  Future<RequestResult<void>> sendOtpEmail({required String email}) {
    return _authAdapter.run<void>(
      operationName: 'auth.sendOtpEmail',
      operation: (auth) => auth.signInWithOtp(
        email: email,
        emailRedirectTo: _environment.authRedirectUrl,
      ),
    );
  }

  Future<RequestResult<void>> signOut() {
    return _authAdapter.run<void>(
      operationName: 'auth.signOut',
      operation: (auth) => auth.signOut(),
    );
  }

  AuthUser _mapUser(User user) {
    final metaName = user.userMetadata?['display_name'];
    return AuthUser(
      id: user.id,
      email: user.email ?? '',
      displayName: metaName is String ? metaName : null,
      emailConfirmed: user.emailConfirmedAt != null,
    );
  }
}
