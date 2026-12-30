import '../../../../core/networking/adapters/supabase_adapters.dart';
import '../../../../core/networking/request_manager/request_models.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/supabase/supabase_tables.dart';
import '../../domain/entities/post.dart';
import '../models/post_dto.dart';

final class PostsRemoteDataSource {
  const PostsRemoteDataSource(this._dbAdapter);

  final SupabaseDbAdapter _dbAdapter;

  Future<RequestResult<List<Post>>> fetchPosts() {
    return _dbAdapter.run<List<Post>>(
      metadata: const RequestMetadata(
        operationName: 'posts.list',
        operationType: RequestOperationType.supabaseDb,
        dedupeKey: 'posts.list',
        featureTag: 'posts',
      ),
      config: const RequestConfig(coalesceInFlight: true),
      operation: (client) async {
        final rows = await client
            .from(SupabaseTables.posts)
            .select('*, profiles(display_name, username, avatar_url)')
            .isFilter('deleted_at', null)
            .order('created_at', ascending: false)
            .limit(40);
        return rows.map(PostDto.fromJson).toList(growable: false);
      },
    );
  }

  Future<RequestResult<Post>> createPost({
    required String authorId,
    required String authorName,
    required String authorHandle,
    required String title,
    required String body,
    required String tone,
    String mediaType = 'text',
    String? imageUrl,
    String? audioUrl,
    int? durationSeconds,
    int cardColorIndex = 0,
  }) {
    return _dbAdapter.run<Post>(
      metadata: const RequestMetadata(
        operationName: 'posts.create',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'posts',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final row = await client
            .from(SupabaseTables.posts)
            .insert({
              'author_id': authorId,
              'title': title.trim(),
              'body': body.trim(),
              'tone': tone,
              'media_type': mediaType,
              'image_url': imageUrl,
              'audio_url': audioUrl,
              'duration_seconds': durationSeconds,
              'card_color_index': cardColorIndex,
            })
            .select('*, profiles(display_name, username, avatar_url)')
            .single();
        return PostDto.fromJson(row);
      },
    );
  }

  Future<RequestResult<Post>> updatePost({
    required String postId,
    required String title,
    required String body,
  }) {
    return _dbAdapter.run<Post>(
      metadata: const RequestMetadata(
        operationName: 'posts.update',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'posts',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        final row = await client
            .from(SupabaseTables.posts)
            .update({'title': title.trim(), 'body': body.trim()})
            .eq('id', postId)
            .select('*, profiles(display_name, username, avatar_url)')
            .single();
        return PostDto.fromJson(row);
      },
    );
  }

  Future<RequestResult<void>> deletePost(String postId) {
    return _dbAdapter.run<void>(
      metadata: const RequestMetadata(
        operationName: 'posts.delete',
        operationType: RequestOperationType.supabaseDb,
        featureTag: 'posts',
        isMutation: true,
      ),
      config: const RequestConfig(priority: RequestPriority.high),
      operation: (client) async {
        await client
            .from(SupabaseTables.posts)
            .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
            .eq('id', postId);
      },
    );
  }
}
