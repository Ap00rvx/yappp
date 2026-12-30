import '../../../../core/networking/request_manager/request_result.dart';
import '../entities/auth_user.dart';

/// Domain contract for authentication operations.
abstract interface class AuthRepository {
  AuthUser? get currentUser;

  /// Emits the active [AuthUser] or `null` whenever session state changes.
  Stream<AuthUser?> get authStateChanges;

  Future<RequestResult<AuthUser>> signInWithPassword({
    required String email,
    required String password,
  });

  Future<RequestResult<AuthUser?>> signUpWithPassword({
    required String email,
    required String password,
    String? displayName,
  });

  /// Sends a magic link / OTP email using the configured deep-link redirect.
  Future<RequestResult<void>> sendOtpEmail({required String email});

  Future<RequestResult<void>> signOut();
}
