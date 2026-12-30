import '../../../../core/networking/request_manager/request_result.dart';
import '../entities/post.dart';

abstract interface class PostsRepository {
  Future<RequestResult<List<Post>>> fetchPosts();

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
  });

  Future<RequestResult<Post>> updatePost({
    required String postId,
    required String title,
    required String body,
  });

  Future<RequestResult<void>> deletePost(String postId);
}
