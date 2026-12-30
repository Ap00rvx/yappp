import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_datasource.dart';

final class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._remote);

  final ProfileRemoteDataSource _remote;

  @override
  Future<RequestResult<UserProfile>> fetchMyProfile(String userId) =>
      _remote.fetchProfile(userId);

  @override
  Future<RequestResult<UserProfile>> updateMyProfile({
    required String userId,
    required String displayName,
    String? username,
    String bio = '',
    String? avatarUrl,
  }) => _remote.updateProfile(
    userId: userId,
    displayName: displayName,
    username: username,
    bio: bio,
    avatarUrl: avatarUrl,
  );

  @override
  Future<RequestResult<List<UserProfile>>> searchProfiles({
    required String query,
    required String excludeUserId,
  }) => _remote.searchProfiles(query: query, excludeUserId: excludeUserId);
}
