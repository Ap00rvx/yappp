import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:yappp/core/errors/app_failure.dart';
import 'package:yappp/core/networking/request_manager/request_result.dart';
import 'package:yappp/core/utils/clock.dart';
import 'package:yappp/core/utils/id_generator.dart';
import 'package:yappp/features/posts/domain/entities/post.dart';
import 'package:yappp/features/posts/domain/repositories/posts_repository.dart';
import 'package:yappp/features/posts/presentation/bloc/posts_bloc.dart';

class _MockPostsRepository extends Mock implements PostsRepository {}

class _FixedIdGenerator implements IdGenerator {
  @override
  String nextId() => 'post-temp-1';
}

class _FixedClock implements Clock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 30, 18);
}

void main() {
  late _MockPostsRepository repository;
  final now = DateTime.utc(2026, 12, 30, 18);

  setUp(() {
    repository = _MockPostsRepository();
  });

  blocTest<PostsBloc, PostsState>(
    'creates a post optimistically and replaces with server record',
    build: () {
      final serverPost = Post(
        id: 'srv-post-1',
        authorId: 'u1',
        authorHandle: '@apurva',
        authorName: 'Apurva',
        title: 'Quiet evening walk',
        body: 'Quiet evening walk',
        createdAt: now,
      );
      when(
        () => repository.createPost(
          authorId: 'u1',
          authorName: 'Apurva',
          authorHandle: '@apurva',
          title: 'Quiet evening walk',
          body: 'Quiet evening walk',
          tone: 'Formal',
        ),
      ).thenAnswer(
        (_) async => RequestSuccess<Post>(
          data: serverPost,
          requestId: 'r1',
          duration: Duration.zero,
        ),
      );
      return PostsBloc(
        repository: repository,
        idGenerator: _FixedIdGenerator(),
        clock: _FixedClock(),
      );
    },
    act: (bloc) => bloc.add(
      const PostCreateRequested(
        authorId: 'u1',
        authorName: 'Apurva',
        authorHandle: '@apurva',
        body: 'Quiet evening walk',
      ),
    ),
    expect: () => [
      PostsState(
        posts: [
          Post(
            id: 'post-temp-1',
            authorId: 'u1',
            authorHandle: '@apurva',
            authorName: 'Apurva',
            title: 'Quiet evening walk',
            body: 'Quiet evening walk',
            createdAt: now,
            isPending: true,
          ),
        ],
        isPublishing: true,
      ),
      PostsState(
        posts: [
          Post(
            id: 'srv-post-1',
            authorId: 'u1',
            authorHandle: '@apurva',
            authorName: 'Apurva',
            title: 'Quiet evening walk',
            body: 'Quiet evening walk',
            createdAt: now,
          ),
        ],
      ),
    ],
  );

  blocTest<PostsBloc, PostsState>(
    'rolls back optimistic post on failure',
    build: () {
      when(
        () => repository.createPost(
          authorId: 'u1',
          authorName: 'Apurva',
          authorHandle: '@apurva',
          title: 'Oops',
          body: 'Oops',
          tone: 'Casual',
        ),
      ).thenAnswer(
        (_) async => const RequestFailure<Post>(
          failure: NetworkFailure.offline(),
          requestId: 'r2',
          duration: Duration.zero,
        ),
      );
      return PostsBloc(
        repository: repository,
        idGenerator: _FixedIdGenerator(),
        clock: _FixedClock(),
      );
    },
    act: (bloc) => bloc.add(
      const PostCreateRequested(
        authorId: 'u1',
        authorName: 'Apurva',
        authorHandle: '@apurva',
        body: 'Oops',
        tone: 'Casual',
      ),
    ),
    expect: () => [
      PostsState(
        posts: [
          Post(
            id: 'post-temp-1',
            authorId: 'u1',
            authorHandle: '@apurva',
            authorName: 'Apurva',
            title: 'Oops',
            body: 'Oops',
            tone: 'Casual',
            createdAt: now,
            isPending: true,
          ),
        ],
        isPublishing: true,
      ),
      const PostsState(failure: NetworkFailure.offline()),
    ],
  );
}
