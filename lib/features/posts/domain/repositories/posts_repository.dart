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
    int cardColorIndex = 0,
  });
}
