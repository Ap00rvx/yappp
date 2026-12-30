import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../domain/entities/user_profile.dart';
import '../models/profile_dto.dart';

final class ProfileRemoteDataSource {
  const ProfileRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  Future<RequestResult<UserProfile>> fetchProfile(String userId) {
    return _dbAdapter.run<UserProfile>(
      metadata: RequestMetadata(
        operationName: 'profile.fetch',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'profile:$userId',
        featureTag: 'profile',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final row = await client
            .from(SupabaseTables.profiles)
            .select()
            .eq('id', userId)
            .single();
        return ProfileDto.fromJson(row);
      },
    );
  }

  Future<RequestResult<UserProfile>> updateProfile({
    required String userId,
    required String displayName,
    String? username,
    String bio = '',
    String? avatarUrl,
  }) {
    final trimmedUsername = username?.trim();
    return _dbAdapter.run<UserProfile>(
      metadata: const RequestMetadata(
        operationName: 'profile.update',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'profile',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final payload = <String, Object?>{
          'display_name': displayName.trim(),
          'bio': bio.trim(),
          if (trimmedUsername != null && trimmedUsername.isNotEmpty)
            'username': trimmedUsername,
          if (avatarUrl != null && avatarUrl.isNotEmpty)
            'avatar_url': avatarUrl,
        };
        final row = await client
            .from(SupabaseTables.profiles)
            .update(payload)
            .eq('id', userId)
            .select()
            .single();
        return ProfileDto.fromJson(row);
      },
    );
  }

  Future<RequestResult<List<UserProfile>>> searchProfiles({
    required String query,
    required String excludeUserId,
  }) {
    final clean = query.trim();
    return _dbAdapter.run<List<UserProfile>>(
      metadata: RequestMetadata(
        operationName: 'profile.search',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'profile.search:$clean',
        featureTag: 'contacts',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final baseQuery = client
            .from(SupabaseTables.profiles)
            .select()
            .neq('id', excludeUserId)
            .isFilter('deleted_at', null);

        final rows = clean.isEmpty
            ? await baseQuery.order('created_at', ascending: false).limit(25)
            : await baseQuery
                  .or('display_name.ilike.%$clean%,username.ilike.%$clean%')
                  .limit(25);

        return rows.map(ProfileDto.fromJson).toList(growable: false);
      },
    );
  }
}
