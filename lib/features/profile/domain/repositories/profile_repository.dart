import '../../../../core/networking/request_manager/request_result.dart';
import '../entities/user_profile.dart';

abstract interface class ProfileRepository {
  Future<RequestResult<UserProfile>> fetchMyProfile(String userId);

  Future<RequestResult<UserProfile>> updateMyProfile({
    required String userId,
    required String displayName,
    String? username,
    String bio = '',
    String? avatarUrl,
  });

  Future<RequestResult<List<UserProfile>>> searchProfiles({
    required String query,
    required String excludeUserId,
  });
}
