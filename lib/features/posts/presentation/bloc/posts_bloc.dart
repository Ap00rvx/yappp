import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/id_generator.dart';
import '../../domain/entities/post.dart';
import '../../domain/repositories/posts_repository.dart';

sealed class PostsEvent extends Equatable {
  const PostsEvent();
  @override
  List<Object?> get props => const [];
}

final class PostsLoadRequested extends PostsEvent {
  const PostsLoadRequested();
}

final class PostCreateRequested extends PostsEvent {
  const PostCreateRequested({
    required this.authorId,
    required this.authorName,
    required this.authorHandle,
    required this.body,
    this.title = '',
    this.tone = 'Formal',
    this.mediaType = 'text',
    this.imageUrl,
    this.audioUrl,
    this.durationSeconds,
  });

  final String authorId;
  final String authorName;
  final String authorHandle;
  final String title;
  final String body;
  final String tone;
  final String mediaType;
  final String? imageUrl;
  final String? audioUrl;
  final int? durationSeconds;

  @override
  List<Object?> get props => [
    authorId,
    authorName,
    authorHandle,
    title,
    body,
    tone,
    mediaType,
    imageUrl,
    audioUrl,
    durationSeconds,
  ];
}

final class PostUpdateRequested extends PostsEvent {
  const PostUpdateRequested({
    required this.postId,
    required this.title,
    required this.body,
  });

  final String postId;
  final String title;
  final String body;

  @override
  List<Object?> get props => [postId, title, body];
}

final class PostDeleteRequested extends PostsEvent {
  const PostDeleteRequested(this.postId);
  final String postId;

  @override
  List<Object?> get props => [postId];
}

final class PostsState extends Equatable {
  const PostsState({
    this.posts = const <Post>[],
    this.isLoading = false,
    this.isPublishing = false,
    this.failure,
  });

  final List<Post> posts;
  final bool isLoading;
  final bool isPublishing;
  final AppFailure? failure;

  PostsState copyWith({
    List<Post>? posts,
    bool? isLoading,
    bool? isPublishing,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return PostsState(
      posts: posts ?? this.posts,
      isLoading: isLoading ?? this.isLoading,
      isPublishing: isPublishing ?? this.isPublishing,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [posts, isLoading, isPublishing, failure];
}

/// Manages loading and optimistically publishing user posts in the feed.
final class PostsBloc extends Bloc<PostsEvent, PostsState> {
  PostsBloc({
    required PostsRepository repository,
    required IdGenerator idGenerator,
    Clock clock = const SystemClock(),
  }) : _repository = repository,
       _idGenerator = idGenerator,
       _clock = clock,
       super(const PostsState()) {
    on<PostsLoadRequested>(_onLoad, transformer: restartable());
    on<PostCreateRequested>(_onCreate, transformer: sequential());
    on<PostUpdateRequested>(_onUpdate, transformer: sequential());
    on<PostDeleteRequested>(_onDelete, transformer: sequential());
  }

  final PostsRepository _repository;
  final IdGenerator _idGenerator;
  final Clock _clock;

  Future<void> _onLoad(
    PostsLoadRequested event,
    Emitter<PostsState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearFailure: true));
    final result = await _repository.fetchPosts();
    switch (result) {
      case RequestSuccess(:final data):
        emit(state.copyWith(posts: data, isLoading: false));
      case RequestFailure(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
      case RequestCancelled():
        emit(state.copyWith(isLoading: false));
    }
  }

  Future<void> _onCreate(
    PostCreateRequested event,
    Emitter<PostsState> emit,
  ) async {
    final text = event.body.trim();
    if (text.isEmpty) return;

    final tempId = _idGenerator.nextId();
    final derivedTitle = event.title.trim().isNotEmpty
        ? event.title.trim()
        : (text.length > 28 ? '${text.substring(0, 28)}…' : text);
    final colorIndex = state.posts.length % 4;

    final optimistic = Post(
      id: tempId,
      authorId: event.authorId,
      authorHandle: event.authorHandle,
      authorName: event.authorName,
      title: derivedTitle,
      body: text,
      tone: event.tone,
      mediaType: event.mediaType,
      imageUrl: event.imageUrl,
      audioUrl: event.audioUrl,
      durationSeconds: event.durationSeconds,
      cardColorIndex: colorIndex,
      createdAt: _clock.now(),
      isPending: true,
    );

    emit(
      state.copyWith(
        posts: [optimistic, ...state.posts],
        isPublishing: true,
        clearFailure: true,
      ),
    );

    final result = await _repository.createPost(
      authorId: event.authorId,
      authorName: event.authorName,
      authorHandle: event.authorHandle,
      title: derivedTitle,
      body: text,
      tone: event.tone,
      mediaType: event.mediaType,
      imageUrl: event.imageUrl,
      audioUrl: event.audioUrl,
      durationSeconds: event.durationSeconds,
      cardColorIndex: colorIndex,
    );

    final idx = state.posts.indexWhere((p) => p.id == tempId);
    final updated = List<Post>.of(state.posts);

    switch (result) {
      case RequestSuccess(:final data):
        if (idx != -1) updated[idx] = data;
        emit(state.copyWith(posts: updated, isPublishing: false));
      case RequestFailure(:final failure):
        if (idx != -1) updated.removeAt(idx);
        emit(
          state.copyWith(posts: updated, isPublishing: false, failure: failure),
        );
      case RequestCancelled():
        if (idx != -1) updated.removeAt(idx);
        emit(state.copyWith(posts: updated, isPublishing: false));
    }
  }

  Future<void> _onUpdate(
    PostUpdateRequested event,
    Emitter<PostsState> emit,
  ) async {
    final result = await _repository.updatePost(
      postId: event.postId,
      title: event.title,
      body: event.body,
    );
    switch (result) {
      case RequestSuccess(:final data):
        final list = List<Post>.of(state.posts);
        final idx = list.indexWhere((p) => p.id == data.id);
        if (idx != -1) list[idx] = data;
        emit(state.copyWith(posts: list, clearFailure: true));
      case RequestFailure(:final failure):
        emit(state.copyWith(failure: failure));
      case RequestCancelled():
        break;
    }
  }

  Future<void> _onDelete(
    PostDeleteRequested event,
    Emitter<PostsState> emit,
  ) async {
    final previous = state.posts;
    emit(
      state.copyWith(
        posts: previous.where((p) => p.id != event.postId).toList(),
        clearFailure: true,
      ),
    );
    final result = await _repository.deletePost(event.postId);
    if (result is RequestFailure<void>) {
      emit(state.copyWith(posts: previous, failure: result.failure));
    }
  }
}
