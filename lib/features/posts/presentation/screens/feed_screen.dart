import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/realtime/realtime_manager.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/voice_note_player.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../contacts/presentation/bloc/contacts_bloc.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../../../media/data/media_service.dart';
import '../../../media/data/voice_note_service.dart';
import '../../../notifications/presentation/bloc/notifications_bloc.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../domain/entities/post.dart';
import '../bloc/posts_bloc.dart';
import '../widgets/circle_shortcuts_strip.dart';
import '../widgets/gentle_prompt_banner.dart';

/// Home feed screen faithfully styled after *Your Journey With Friends*:
/// blush-pink gradient canvas, horizontal friends row, inline "Start a post"
/// card, featured voice-note waveform, and a 2-column moments grid.
class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.onAddFriend,
    required this.onOpenSearch,
    required this.composerFocusNode,
  });

  final VoidCallback onAddFriend;
  final VoidCallback onOpenSearch;
  final FocusNode composerFocusNode;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _composerController = TextEditingController();
  static const _tones = ['Formal', 'Casual', 'Thoughtful', 'Voice'];
  int _toneIndex = 0;
  bool _isPlayingSample = false;
  bool _isUploadingImage = false;
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  PickedMedia? _selectedMedia;
  RecordedVoiceNote? _recordedVoice;

  static final List<Post> _seedMoments = [
    Post(
      id: 'seed-1',
      authorId: 'seed',
      authorHandle: '@gutsyheart',
      authorName: 'Gutsy',
      title: 'Thoughts before bed',
      body: 'A challenge club with rare but meaningful posts',
      createdAt: DateTime.utc(2025, 12, 28),
    ),
    Post(
      id: 'seed-2',
      authorId: 'seed',
      authorHandle: '@feera',
      authorName: 'Feera',
      title: '10 minutes of silence',
      body: 'Participants take a break every day and share their feelings',
      cardColorIndex: 1,
      createdAt: DateTime.utc(2026),
    ),
    Post(
      id: 'seed-3',
      authorId: 'seed',
      authorHandle: '@kevin',
      authorName: 'Kevin',
      title: "It's okay not to know",
      body: 'Honest notes when life is still figuring itself out',
      cardColorIndex: 2,
      createdAt: DateTime.utc(2026, 1, 2),
    ),
    Post(
      id: 'seed-4',
      authorId: 'seed',
      authorHandle: '@laila',
      authorName: 'Laila',
      title: 'Anti-comparison',
      body: 'Small wins, unedited frames, and calm progress',
      cardColorIndex: 3,
      createdAt: DateTime.utc(2026, 1, 4),
    ),
  ];

  void _refreshFeed() {
    context.read<PostsBloc>().add(const PostsLoadRequested());
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      context.read<ContactsBloc>().add(
        ContactsSearchRequested(query: '', excludeUserId: authState.user.id),
      );
      context.read<ConversationsBloc>().add(
        ConversationsLoadRequested(authState.user.id),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshFeed();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _composerController.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (!sl.isRegistered<VoiceNoteService>()) return;
    final voice = sl<VoiceNoteService>();

    if (_isRecording) {
      _recordTimer?.cancel();
      final note = await voice.stopRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordedVoice = note;
      });
      return;
    }

    final started = await voice.startRecording();
    if (!mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission is required.')),
      );
      return;
    }

    setState(() {
      _isRecording = true;
      _recordSeconds = 0;
      _recordedVoice = null;
    });
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _recordSeconds++);
      }
    });
  }

  void _cycleTone() {
    setState(() => _toneIndex = (_toneIndex + 1) % _tones.length);
  }

  Future<void> _pickMedia(ImageSource source) async {
    if (!sl.isRegistered<MediaService>()) return;
    final picked = await sl<MediaService>().pickImage(source: source);
    if (picked != null && mounted) {
      setState(() => _selectedMedia = picked);
    }
  }

  Future<void> _publishPost() async {
    final text = _composerController.text.trim();
    final voiceNote = _recordedVoice;
    if ((text.isEmpty && voiceNote == null) || _isUploadingImage) return;

    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    if (user == null) return;

    String? imageUrl;
    final media = _selectedMedia;
    if (media != null && sl.isRegistered<MediaService>()) {
      setState(() => _isUploadingImage = true);
      final upload = await sl<MediaService>().uploadPostImage(
        userId: user.id,
        media: media,
      );
      if (!mounted) return;
      setState(() => _isUploadingImage = false);
      switch (upload) {
        case RequestSuccess(:final data):
          imageUrl = data;
        case RequestFailure(:final failure):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(FailureMessageMapper.toUserMessage(failure)),
            ),
          );
          return;
        case RequestCancelled():
          return;
      }
    }

    String? audioUrl;
    if (voiceNote != null && sl.isRegistered<VoiceNoteService>()) {
      setState(() => _isUploadingImage = true);
      final upload = await sl<VoiceNoteService>().uploadPostVoiceNote(
        userId: user.id,
        note: voiceNote,
      );
      if (!mounted) return;
      setState(() => _isUploadingImage = false);
      switch (upload) {
        case RequestSuccess(:final data):
          audioUrl = data;
        case RequestFailure(:final failure):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(FailureMessageMapper.toUserMessage(failure)),
            ),
          );
          return;
        case RequestCancelled():
          return;
      }
    }

    final name = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : user.email.split('@').first;
    final finalBody = text.isNotEmpty ? text : 'Voice note';

    context.read<PostsBloc>().add(
      PostCreateRequested(
        authorId: user.id,
        authorName: name,
        authorHandle: '@${user.email.split('@').first}',
        body: finalBody,
        tone: audioUrl != null ? 'Voice' : _tones[_toneIndex],
        mediaType: audioUrl != null
            ? 'voice'
            : (imageUrl != null ? 'image' : 'text'),
        imageUrl: imageUrl,
        audioUrl: audioUrl,
        durationSeconds: voiceNote?.durationSeconds,
      ),
    );
    _composerController.clear();
    _selectedMedia = null;
    _recordedVoice = null;
    widget.composerFocusNode.unfocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final authState = context.watch<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    final hasContent =
        _composerController.text.trim().isNotEmpty || _recordedVoice != null;

    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
      child: SafeArea(
        bottom: false,
        child: BlocListener<PostsBloc, PostsState>(
          listener: (context, state) {
            if (state.failure != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    FailureMessageMapper.toUserMessage(state.failure!),
                  ),
                ),
              );
            }
          },
          child: RefreshIndicator(
            color: AppColors.primary,
            backgroundColor: AppColors.surfaceElevated,
            onRefresh: () async {
              final postsBloc = context.read<PostsBloc>();
              final authState = context.read<AuthBloc>().state;
              postsBloc.add(const PostsLoadRequested());
              if (authState is AuthAuthenticated) {
                context.read<ContactsBloc>().add(
                  ContactsSearchRequested(
                    query: '',
                    excludeUserId: authState.user.id,
                  ),
                );
              }
              await postsBloc.stream
                  .firstWhere((s) => !s.isLoading)
                  .timeout(
                    const Duration(seconds: 6),
                    onTimeout: () => postsBloc.state,
                  );
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    110,
                  ),
                  sliver: SliverList.list(
                    children: [
                      // Header row
                      Row(
                        children: [
                          BlocBuilder<ProfileBloc, ProfileState>(
                            builder: (context, profileState) {
                              final profile = profileState is ProfileLoaded
                                  ? profileState.profile
                                  : null;
                              final url = profile?.avatarUrl;
                              return AppAvatar(
                                initials:
                                    profile?.initials ?? user?.initials ?? 'YA',
                                imageProvider: url != null && url.isNotEmpty
                                    ? NetworkImage(url)
                                    : null,
                                size: 50,
                              );
                            },
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Your Journey\nWith Friends',
                              style: textTheme.headlineSmall?.copyWith(
                                height: 1.12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          _ActivityBellButton(
                            onPressed: () async {
                              await context.push(AppRoutes.notificationsPath);
                              if (mounted) _refreshFeed();
                            },
                          ),
                          const SizedBox(width: 8),
                          _CircleIconButton(
                            icon: Icons.search_rounded,
                            iconColor: AppColors.primary,
                            tooltip: 'Search friends',
                            onPressed: widget.onOpenSearch,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Friends strip
                      SizedBox(
                        height: 88,
                        child: BlocBuilder<ContactsBloc, ContactsState>(
                          builder: (context, state) {
                            final friends = state is ContactsLoaded
                                ? (state.snapshot.acceptedFriends.isNotEmpty
                                      ? state.snapshot.acceptedFriends
                                      : state.profiles)
                                : const <UserProfile>[];

                            return ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _FriendChip(
                                  label: 'Add Friend',
                                  child: GestureDetector(
                                    onTap: widget.onAddFriend,
                                    child: Container(
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.08,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.38,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.add_rounded,
                                        color: AppColors.primary,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                ),
                                for (final friend in friends)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 12),
                                    child: GestureDetector(
                                      onTap: () => context.push(
                                        AppRoutes.userProfileLocation(
                                          friend.id,
                                        ),
                                        extra: friend,
                                      ),
                                      child: _FriendChip(
                                        label: friend.effectiveName
                                            .split(' ')
                                            .first,
                                        child: StreamBuilder<Set<String>>(
                                          stream:
                                              sl.isRegistered<RealtimeManager>()
                                              ? sl<RealtimeManager>()
                                                    .onlineUserIds
                                              : const Stream<
                                                  Set<String>
                                                >.empty(),
                                          initialData:
                                              sl.isRegistered<RealtimeManager>()
                                              ? sl<RealtimeManager>()
                                                    .currentOnlineUserIds
                                              : const <String>{},
                                          builder: (context, snapshot) {
                                            final online =
                                                friend.isOnline ||
                                                (snapshot.data?.contains(
                                                      friend.id,
                                                    ) ??
                                                    false);
                                            return AppAvatar(
                                              initials: friend.initials,
                                              imageProvider:
                                                  friend.avatarUrl != null &&
                                                      friend
                                                          .avatarUrl!
                                                          .isNotEmpty
                                                  ? NetworkImage(
                                                      friend.avatarUrl!,
                                                    )
                                                  : null,
                                              size: 58,
                                              isOnline: online,
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                if (friends.isEmpty)
                                  for (final sample in const [
                                    ('Adzana', 'AD'),
                                    ('Feera', 'FE'),
                                    ('Kevin', 'KE'),
                                    ('Laila', 'LA'),
                                    ('Fernando', 'FN'),
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.only(left: 12),
                                      child: _FriendChip(
                                        label: sample.$1,
                                        child: AppAvatar(
                                          initials: sample.$2,
                                          size: 58,
                                        ),
                                      ),
                                    ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Frosted-glass circle shortcuts (stacked avatars, no names)
                      CircleShortcutsStrip(
                        onAfterNavigate: () {
                          if (mounted) _refreshFeed();
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Gentle typewriter prompt banner
                      GentlePromptBanner(
                        onTapPrompt: (_) {
                          widget.composerFocusNode.requestFocus();
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),

                      // "Start a post" composer card
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.10),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
                        child: Column(
                          children: [
                            TextField(
                              controller: _composerController,
                              focusNode: widget.composerFocusNode,
                              minLines: 2,
                              maxLines: 5,
                              onChanged: (_) => setState(() {}),
                              style: textTheme.bodyLarge?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Start a post',
                                hintStyle: textTheme.titleMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            if (_selectedMedia != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: AppRadii.borderMd,
                                    child: Image.memory(
                                      _selectedMedia!.bytes,
                                      height: 120,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: GestureDetector(
                                      onTap: () =>
                                          setState(() => _selectedMedia = null),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.6,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (_isRecording) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: const BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: AppRadii.borderPill,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.graphic_eq_rounded,
                                      color: AppColors.danger,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Recording… 0:${_recordSeconds.toString().padLeft(2, '0')}',
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.textPrimary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const Spacer(),
                                    TextButton(
                                      onPressed: _toggleRecording,
                                      child: const Text('Stop'),
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (_recordedVoice != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              VoiceNotePlayer(
                                bytes: _recordedVoice!.bytes,
                                durationSeconds:
                                    _recordedVoice!.durationSeconds,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: _cycleTone,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: AppRadii.borderPill,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 14,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _tones[_toneIndex],
                                          style: textTheme.labelSmall?.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Gallery photo',
                                  onPressed: () =>
                                      _pickMedia(ImageSource.gallery),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: _isRecording
                                      ? 'Stop recording'
                                      : 'Record voice note',
                                  onPressed: _toggleRecording,
                                  icon: Icon(
                                    _isRecording
                                        ? Icons.stop_circle_outlined
                                        : Icons.mic_none_rounded,
                                    color: _isRecording
                                        ? AppColors.danger
                                        : AppColors.primary,
                                    size: 21,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Take photo',
                                  onPressed: () =>
                                      _pickMedia(ImageSource.camera),
                                  icon: const Icon(
                                    Icons.photo_camera_outlined,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                ),
                                if (hasContent) ...[
                                  const SizedBox(width: 4),
                                  FilledButton(
                                    onPressed: _isUploadingImage
                                        ? null
                                        : _publishPost,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.charcoal,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      minimumSize: const Size(0, 34),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: _isUploadingImage
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text('Post'),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Chronological feed (newest first): audio-only posts as
                      // full-width rows inline with bento clusters of visual posts.
                      BlocBuilder<PostsBloc, PostsState>(
                        builder: (context, state) {
                          final allPosts = List<Post>.of(
                            state.posts.isNotEmpty ? state.posts : _seedMoments,
                          )..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                          final hasAnyAudio = allPosts.any(
                            (p) =>
                                p.audioUrl != null &&
                                (p.imageUrl == null || p.imageUrl!.isEmpty),
                          );

                          final sections = <Widget>[];
                          final visualBuffer = <Post>[];

                          void flushVisuals() {
                            if (visualBuffer.isEmpty) return;
                            sections
                              ..add(
                                _BentoPostsGrid(
                                  posts: List<Post>.of(visualBuffer),
                                ),
                              )
                              ..add(const SizedBox(height: AppSpacing.lg));
                            visualBuffer.clear();
                          }

                          if (!hasAnyAudio && state.posts.isEmpty) {
                            sections
                              ..add(
                                _FeaturedSampleVoiceRow(
                                  isPlaying: _isPlayingSample,
                                  onToggle: () => setState(
                                    () => _isPlayingSample = !_isPlayingSample,
                                  ),
                                ),
                              )
                              ..add(const SizedBox(height: AppSpacing.lg));
                          }

                          for (final post in allPosts) {
                            final isAudioOnly =
                                post.audioUrl != null &&
                                (post.imageUrl == null ||
                                    post.imageUrl!.isEmpty);
                            if (isAudioOnly) {
                              flushVisuals();
                              sections
                                ..add(_VoicePostRow(post: post))
                                ..add(const SizedBox(height: AppSpacing.lg));
                            } else {
                              visualBuffer.add(post);
                            }
                          }
                          flushVisuals();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: sections,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.iconColor,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.32)),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }
}

class _ActivityBellButton extends StatelessWidget {
  const _ActivityBellButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    NotificationsBloc? bloc;
    try {
      bloc = context.read<NotificationsBloc>();
    } catch (_) {
      bloc = null;
    }

    Widget buildBell(int unreadCount) => Stack(
      clipBehavior: Clip.none,
      children: [
        _CircleIconButton(
          icon: unreadCount > 0
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          iconColor: unreadCount > 0
              ? AppColors.primaryBright
              : AppColors.primary,
          tooltip: 'Activity',
          onPressed: onPressed,
        ),
        if (unreadCount > 0)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: unreadCount < 10 ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: unreadCount < 10 ? null : AppRadii.borderPill,
                border: Border.all(color: AppColors.surfaceVoid, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.65),
                    blurRadius: 10,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );

    if (bloc == null) return buildBell(0);
    return BlocBuilder<NotificationsBloc, NotificationsState>(
      bloc: bloc,
      builder: (context, state) => buildBell(state.unreadCount),
    );
  }
}

class _FriendChip extends StatelessWidget {
  const _FriendChip({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      child: Column(
        children: [
          child,
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _VoicePostRow extends StatelessWidget {
  const _VoicePostRow({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: () async {
        final postsBloc = context.read<PostsBloc>();
        await context.push(AppRoutes.postDetailLocation(post.id), extra: post);
        if (context.mounted) {
          postsBloc.add(const PostsLoadRequested());
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppAvatar(
                initials: post.initials,
                imageProvider:
                    post.authorAvatarUrl != null &&
                        post.authorAvatarUrl!.isNotEmpty
                    ? NetworkImage(post.authorAvatarUrl!)
                    : null,
                size: 46,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.authorHandle,
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      post.title.isEmpty ? post.authorName : post.title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (post.body.isNotEmpty)
                      Text(
                        post.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          VoiceNotePlayer(
            audioUrl: post.audioUrl,
            durationSeconds: post.durationSeconds ?? 0,
          ),
        ],
      ),
    );
  }
}

class _FeaturedSampleVoiceRow extends StatelessWidget {
  const _FeaturedSampleVoiceRow({
    required this.isPlaying,
    required this.onToggle,
  });

  final bool isPlaying;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppAvatar(initials: 'GH', size: 46),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '@gutsyheart',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Conversations without filters',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Honest discussions without the perfect picture',
                    style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            GestureDetector(
              onTap: onToggle,
              child: Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: AppColors.charcoal,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppRadii.borderPill,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: CustomPaint(
                        size: const Size(double.infinity, 28),
                        painter: _WaveformPainter(active: isPlaying),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '10:53',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Asymmetric bento grid alternating (1 tall + 2 stacked) clusters.
class _BentoPostsGrid extends StatelessWidget {
  const _BentoPostsGrid({required this.posts});

  final List<Post> posts;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var i = 0;
    var clusterIndex = 0;

    while (i < posts.length) {
      final remaining = posts.length - i;
      if (remaining >= 3) {
        final tallFirst = clusterIndex.isEven;
        final tallCard = SizedBox(
          height: 284,
          child: _MomentCard(post: posts[i], patternIndex: i),
        );
        final stacked = Column(
          children: [
            SizedBox(
              height: 136,
              child: _MomentCard(post: posts[i + 1], patternIndex: i + 1),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 136,
              child: _MomentCard(post: posts[i + 2], patternIndex: i + 2),
            ),
          ],
        );

        rows.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: tallFirst ? tallCard : stacked),
              const SizedBox(width: 12),
              Expanded(child: tallFirst ? stacked : tallCard),
            ],
          ),
        );
        i += 3;
        clusterIndex++;
      } else if (remaining == 2) {
        rows.add(
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 184,
                  child: _MomentCard(post: posts[i], patternIndex: i),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 184,
                  child: _MomentCard(post: posts[i + 1], patternIndex: i + 1),
                ),
              ),
            ],
          ),
        );
        i += 2;
      } else {
        rows.add(
          SizedBox(
            height: 168,
            width: double.infinity,
            child: _MomentCard(post: posts[i], patternIndex: i),
          ),
        );
        i += 1;
      }

      if (i < posts.length) {
        rows.add(const SizedBox(height: 12));
      }
    }

    return Column(children: rows);
  }
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.post, required this.patternIndex});

  final Post post;
  final int patternIndex;

  @override
  Widget build(BuildContext context) {
    final bg =
        AppColors.postCardPalette[post.cardColorIndex %
            AppColors.postCardPalette.length];
    final textTheme = Theme.of(context).textTheme;
    final hasImage = post.imageUrl != null && post.imageUrl!.isNotEmpty;
    final hasAudio = post.audioUrl != null && post.audioUrl!.isNotEmpty;
    final hasAvatar =
        post.authorAvatarUrl != null && post.authorAvatarUrl!.isNotEmpty;

    return GestureDetector(
      onTap: () async {
        final postsBloc = context.read<PostsBloc>();
        await context.push(AppRoutes.postDetailLocation(post.id), extra: post);
        if (context.mounted) {
          postsBloc.add(const PostsLoadRequested());
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: bg,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [bg.withValues(alpha: 0.88), bg],
                ),
              ),
            ),
            if (!hasImage)
              CustomPaint(
                painter: _CardIllustrationPainter(variant: patternIndex % 4),
              ),
            if (hasImage)
              Hero(
                tag: 'post-image-${post.id}',
                child: Image.network(
                  post.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            if (hasImage)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.5),
                      Colors.black.withValues(alpha: 0.14),
                      Colors.black.withValues(alpha: 0.62),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppAvatar(
                        initials: post.initials,
                        imageProvider: hasAvatar
                            ? NetworkImage(post.authorAvatarUrl!)
                            : null,
                        size: 24,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          post.authorHandle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (hasAudio)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.graphic_eq_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    post.title.isEmpty ? post.authorName : post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    post.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.94),
                      fontSize: 11.5,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm, organic Flutter-native vector illustrations so text-only bento cards
/// have texture and personality rather than flat solid colors.
class _CardIllustrationPainter extends CustomPainter {
  const _CardIllustrationPainter({required this.variant});

  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final softFill = Paint()..color = Colors.white.withValues(alpha: 0.12);
    final softStroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    switch (variant) {
      case 0:
        final center = Offset(size.width * 0.85, size.height * 0.78);
        canvas
          ..drawCircle(center, size.width * 0.52, softFill)
          ..drawCircle(center, size.width * 0.36, softStroke)
          ..drawCircle(center, size.width * 0.68, softStroke);
      case 1:
        final moonCenter = Offset(size.width * 0.78, size.height * 0.28);
        canvas
          ..drawCircle(moonCenter, size.width * 0.19, softFill)
          ..drawCircle(
            Offset(size.width * 0.2, size.height * 0.78),
            size.width * 0.32,
            softStroke,
          )
          ..drawCircle(
            Offset(size.width * 0.62, size.height * 0.54),
            3,
            softFill,
          )
          ..drawCircle(
            Offset(size.width * 0.48, size.height * 0.22),
            2.5,
            softFill,
          );
      case 2:
        final hill1 = Path()
          ..moveTo(0, size.height * 0.72)
          ..quadraticBezierTo(
            size.width * 0.42,
            size.height * 0.48,
            size.width,
            size.height * 0.76,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        final hill2 = Path()
          ..moveTo(0, size.height * 0.84)
          ..quadraticBezierTo(
            size.width * 0.62,
            size.height * 0.62,
            size.width,
            size.height * 0.88,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas
          ..drawPath(hill1, softFill)
          ..drawPath(hill2, softStroke);
      default:
        canvas
          ..drawOval(
            Rect.fromCenter(
              center: Offset(size.width * 0.82, size.height * 0.66),
              width: size.width * 0.68,
              height: size.height * 0.55,
            ),
            softFill,
          )
          ..drawArc(
            Rect.fromCircle(
              center: Offset(size.width * 0.2, size.height * 0.32),
              radius: size.width * 0.4,
            ),
            0.2,
            2.2,
            false,
            softStroke,
          );
    }
  }

  @override
  bool shouldRepaint(covariant _CardIllustrationPainter oldDelegate) =>
      oldDelegate.variant != variant;
}

class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({required this.active});
  final bool active;

  static const _bars = [
    0.25,
    0.45,
    0.35,
    0.65,
    0.5,
    0.3,
    0.78,
    0.92,
    0.55,
    0.4,
    0.72,
    0.98,
    0.62,
    0.45,
    0.85,
    0.58,
    0.32,
    0.7,
    0.9,
    0.52,
    0.38,
    0.65,
    0.42,
    0.8,
    0.6,
    0.35,
    0.55,
    0.74,
    0.4,
    0.28,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width / (_bars.length * 1.6);
    final gap = barWidth * 0.6;
    final paint = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < _bars.length; i++) {
      final x = i * (barWidth + gap) + barWidth / 2;
      final h = size.height * _bars[i];
      final top = (size.height - h) / 2;
      paint
        ..color = active && i < 14
            ? AppColors.charcoal
            : AppColors.textMuted.withValues(alpha: 0.55)
        ..strokeWidth = barWidth;
      canvas.drawLine(Offset(x, top), Offset(x, top + h), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.active != active;
}
