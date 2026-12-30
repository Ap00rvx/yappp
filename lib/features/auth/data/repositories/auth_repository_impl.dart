import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';

/// Repository implementation mapping auth remote calls into the domain contract.
final class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote);

  final AuthRemoteDataSource _remote;

  @override
  AuthUser? get currentUser => _remote.currentUser;

  @override
  Stream<AuthUser?> get authStateChanges => _remote.authStateChanges;

  @override
  Future<RequestResult<AuthUser>> signInWithPassword({
    required String email,
    required String password,
  }) => _remote.signInWithPassword(email: email, password: password);

  @override
  Future<RequestResult<AuthUser?>> signUpWithPassword({
    required String email,
    required String password,
    String? displayName,
  }) => _remote.signUpWithPassword(
    email: email,
    password: password,
    displayName: displayName,
  );

  @override
  Future<RequestResult<void>> sendOtpEmail({required String email}) =>
      _remote.sendOtpEmail(email: email);

  @override
  Future<RequestResult<void>> signOut() => _remote.signOut();
}
