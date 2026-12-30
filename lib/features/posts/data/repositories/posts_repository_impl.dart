import '../../../../core/networking/request_manager/request_result.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/posts_repository.dart';
import '../datasources/posts_remote_datasource.dart';

final class PostsRepositoryImpl implements PostsRepository {
  const PostsRepositoryImpl(this._remote);

  final PostsRemoteDataSource _remote;

  @override
  Future<RequestResult<List<Post>>> fetchPosts() => _remote.fetchPosts();

  @override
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
  }) => _remote.createPost(
    authorId: authorId,
    authorName: authorName,
    authorHandle: authorHandle,
    title: title,
    body: body,
    tone: tone,
    mediaType: mediaType,
    imageUrl: imageUrl,
    audioUrl: audioUrl,
    durationSeconds: durationSeconds,
    cardColorIndex: cardColorIndex,
  );

  @override
  Future<RequestResult<Post>> updatePost({
    required String postId,
    required String title,
    required String body,
  }) => _remote.updatePost(postId: postId, title: title, body: body);

  @override
  Future<RequestResult<void>> deletePost(String postId) =>
      _remote.deletePost(postId);
}
