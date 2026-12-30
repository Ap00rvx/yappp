import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/realtime/realtime_manager.dart';
import '../../../../shared/components/app_button.dart';
import '../../../../shared/enums/conversation_type.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../contacts/domain/entities/friend_snapshot.dart';
import '../../../contacts/domain/repositories/friends_repository.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../../conversations/domain/repositories/conversations_repository.dart';
import '../../../posts/domain/entities/post.dart';
import '../../../posts/domain/repositories/posts_repository.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/profile_repository.dart';

enum _ProfileFilter { posts, media, voice }

/// Calm blush-pastel friend profile page modeled after the uploaded Profile UI:
/// rounded-square hero avatar, **Posts · Friends · Circles** counts, bio,
/// **My circles** cover strip, filter pills, and a 2-column moments grid.
class FriendProfileScreen extends StatefulWidget {
  const FriendProfileScreen({
    super.key,
    required this.userId,
    this.initialProfile,
  });

  final String userId;
  final UserProfile? initialProfile;

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  UserProfile? _profile;
  FriendSnapshot _snapshot = const FriendSnapshot();
  List<Post> _moments = const [];
  List<Conversation> _circles = const [];
  _ProfileFilter _filter = _ProfileFilter.posts;
  bool _loading = true;
  bool _busy = false;

  String get _currentUserId {
    final s = context.read<AuthBloc>().state;
    return s is AuthAuthenticated ? s.user.id : '';
  }

  bool get _isSelf => _currentUserId == widget.userId;

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    _load();
  }

  Future<void> _load() async {
    final me = _currentUserId;
    final profileRepo = sl.isRegistered<ProfileRepository>()
        ? sl<ProfileRepository>()
        : null;
    final friendsRepo = sl.isRegistered<FriendsRepository>()
        ? sl<FriendsRepository>()
        : null;
    final postsRepo = sl.isRegistered<PostsRepository>()
        ? sl<PostsRepository>()
        : null;
    final convRepo = sl.isRegistered<ConversationsRepository>()
        ? sl<ConversationsRepository>()
        : null;

    if (profileRepo != null) {
      final res = await profileRepo.fetchMyProfile(widget.userId);
      if (res is RequestSuccess<UserProfile> && mounted) {
        _profile = res.data;
      }
    }

    if (friendsRepo != null && me.isNotEmpty) {
      final snapRes = await friendsRepo.fetchSnapshot(me);
      if (snapRes is RequestSuccess<FriendSnapshot> && mounted) {
        _snapshot = snapRes.data;
      }
    }

    if (postsRepo != null) {
      final postsRes = await postsRepo.fetchPosts();
      if (postsRes is RequestSuccess<List<Post>> && mounted) {
        _moments = postsRes.data
            .where((p) => p.authorId == widget.userId)
            .toList(growable: false);
      }
    }

    if (convRepo != null && me.isNotEmpty) {
      final convRes = await convRepo.fetchConversations(me);
      if (convRes is RequestSuccess<List<Conversation>> && mounted) {
        _circles = convRes.data
            .where((c) => c.type == ConversationType.group)
            .toList(growable: false);
      }
    }

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _openDirectChat() async {
    final me = _currentUserId;
    if (me.isEmpty || !sl.isRegistered<ConversationsRepository>()) return;
    setState(() => _busy = true);
    final res = await sl<ConversationsRepository>()
        .getOrCreateDirectConversation(
          currentUserId: me,
          otherUserId: widget.userId,
        );
    if (!mounted) return;
    setState(() => _busy = false);

    switch (res) {
      case RequestSuccess<Conversation>(:final data):
        await context.push(
          AppRoutes.conversationLocation(data.id),
          extra: _profile?.effectiveName ?? data.displayTitle,
        );
      case RequestFailure(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FailureMessageMapper.toUserMessage(failure))),
        );
      case RequestCancelled():
        break;
    }
  }

  Future<void> _handleFriendAction() async {
    final me = _currentUserId;
    if (me.isEmpty || !sl.isRegistered<FriendsRepository>()) return;
    final repo = sl<FriendsRepository>();
    setState(() => _busy = true);

    final status = _snapshot.statusFor(widget.userId);
    RequestResult<void> res;
    if (status == FriendshipStatus.accepted) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove friend?'),
          content: Text(
            'Remove ${_profile?.effectiveName ?? 'this user'} from your friends list?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (confirm != true) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      res = await repo.removeOrCancel(
        currentUserId: me,
        otherUserId: widget.userId,
      );
    } else if (status == FriendshipStatus.incomingPending) {
      res = await repo.acceptRequest(requesterId: widget.userId);
    } else if (status == FriendshipStatus.outgoingPending) {
      res = await repo.removeOrCancel(
        currentUserId: me,
        otherUserId: widget.userId,
      );
    } else {
      res = await repo.sendRequest(
        currentUserId: me,
        targetUserId: widget.userId,
      );
    }

    if (!mounted) return;
    setState(() => _busy = false);

    if (res is RequestFailure<void>) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(FailureMessageMapper.toUserMessage(res.failure)),
        ),
      );
      return;
    }
    await _load();
  }

  List<Post> get _filteredMoments => switch (_filter) {
    _ProfileFilter.posts => _moments,
    _ProfileFilter.media =>
      _moments
          .where((p) => p.imageUrl != null && p.imageUrl!.isNotEmpty)
          .toList(growable: false),
    _ProfileFilter.voice =>
      _moments
          .where((p) => p.audioUrl != null && p.audioUrl!.isNotEmpty)
          .toList(growable: false),
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final profile = _profile;
    final status = _snapshot.statusFor(widget.userId);
    final isFriend = status == FriendshipStatus.accepted;
    final isIncoming = status == FriendshipStatus.incomingPending;
    final isOutgoing = status == FriendshipStatus.outgoingPending;
    final friendLabel = isFriend
        ? 'Unfriend'
        : isIncoming
        ? 'Accept'
        : isOutgoing
        ? 'Cancel'
        : 'Add Friend';
    final filtered = _filteredMoments;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
        child: _loading && profile == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _load,
                child: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    children: [
                      // Header row matching the uploaded Profile concept
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => context.pop(),
                            icon: const Icon(Icons.arrow_back_ios_new_rounded),
                            color: AppColors.textPrimary,
                          ),
                          Expanded(
                            child: Text(
                              'Profile',
                              style: textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Hero: rounded-square avatar + name + handle + 3 stats
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StreamBuilder<Set<String>>(
                            stream: sl.isRegistered<RealtimeManager>()
                                ? sl<RealtimeManager>().onlineUserIds
                                : const Stream<Set<String>>.empty(),
                            initialData: sl.isRegistered<RealtimeManager>()
                                ? sl<RealtimeManager>().currentOnlineUserIds
                                : const <String>{},
                            builder: (context, snapshot) {
                              final online =
                                  (profile?.isOnline ?? false) ||
                                  (snapshot.data?.contains(widget.userId) ??
                                      false);
                              return Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(24),
                                    child: Container(
                                      width: 92,
                                      height: 92,
                                      color: AppColors.primarySoft,
                                      child:
                                          profile?.avatarUrl != null &&
                                              profile!.avatarUrl!.isNotEmpty
                                          ? Image.network(
                                              profile.avatarUrl!,
                                              fit: BoxFit.cover,
                                            )
                                          : Center(
                                              child: Text(
                                                profile?.initials ?? 'YA',
                                                style: textTheme.headlineSmall
                                                    ?.copyWith(
                                                      color: AppColors.primary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  if (online)
                                    Positioned(
                                      right: 6,
                                      bottom: 6,
                                      child: Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: AppColors.online,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.effectiveName ?? 'Friend',
                                  style: textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (profile?.username != null &&
                                    profile!.username!.isNotEmpty)
                                  Text(
                                    '@${profile.username}',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    _StatTile(
                                      count: '${_moments.length}',
                                      label: 'Posts',
                                    ),
                                    _StatTile(
                                      count:
                                          '${_snapshot.acceptedFriends.length}',
                                      label: 'Friends',
                                    ),
                                    _StatTile(
                                      count: '${_circles.length}',
                                      label: 'Circles',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      if (profile?.bio != null &&
                          profile!.bio.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          profile.bio,
                          style: textTheme.bodyLarge?.copyWith(
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ],

                      if (!_isSelf) ...[
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: AppButton(
                                label: 'Message',
                                isLoading: _busy,
                                onPressed: _busy ? null : _openDirectChat,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: AppButton(
                                label: friendLabel,
                                variant: AppButtonVariant.secondary,
                                onPressed: _busy ? null : _handleFriendAction,
                              ),
                            ),
                          ],
                        ),
                      ],

                      // "My circles" card with horizontal rounded-square tiles
                      if (_circles.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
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
                                      Icons.groups_2_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'My circles',
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.primary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              SizedBox(
                                height: 102,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _circles.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, index) {
                                    final circle = _circles[index];
                                    final tint =
                                        AppColors.postCardPalette[index %
                                            AppColors.postCardPalette.length];
                                    return GestureDetector(
                                      onTap: () => context.push(
                                        AppRoutes.conversationLocation(
                                          circle.id,
                                        ),
                                        extra: circle.displayTitle,
                                      ),
                                      child: SizedBox(
                                        width: 78,
                                        child: Column(
                                          children: [
                                            Container(
                                              width: 72,
                                              height: 72,
                                              decoration: BoxDecoration(
                                                color: tint,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                circle.initials,
                                                style: textTheme.titleMedium
                                                    ?.copyWith(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              circle.displayTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Horizontal filter pills (Posts · Media · Voice)
                      const SizedBox(height: AppSpacing.md),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterPill(
                              icon: Icons.photo_outlined,
                              label: 'Post',
                              selected: _filter == _ProfileFilter.posts,
                              onTap: () => setState(
                                () => _filter = _ProfileFilter.posts,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              icon: Icons.perm_media_outlined,
                              label: 'Media',
                              selected: _filter == _ProfileFilter.media,
                              onTap: () => setState(
                                () => _filter = _ProfileFilter.media,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterPill(
                              icon: Icons.graphic_eq_rounded,
                              label: 'Voice',
                              selected: _filter == _ProfileFilter.voice,
                              onTap: () => setState(
                                () => _filter = _ProfileFilter.voice,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // 2-column moments grid
                      if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            'No moments in this tab yet.',
                            style: textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: AppSpacing.sm,
                                mainAxisSpacing: AppSpacing.sm,
                                childAspectRatio: 0.92,
                              ),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final post = filtered[index];
                            final bg =
                                AppColors.postCardPalette[post.cardColorIndex %
                                    AppColors.postCardPalette.length];
                            final hasImg =
                                post.imageUrl != null &&
                                post.imageUrl!.isNotEmpty;
                            final hasAudio =
                                post.audioUrl != null &&
                                post.audioUrl!.isNotEmpty;
                            return GestureDetector(
                              onTap: () => context.push(
                                AppRoutes.postDetailLocation(post.id),
                                extra: post,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(22),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (hasImg)
                                      Image.network(
                                        post.imageUrl!,
                                        fit: BoxFit.cover,
                                      )
                                    else
                                      DecoratedBox(
                                        decoration: BoxDecoration(color: bg),
                                      ),
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.black.withValues(
                                                alpha: 0.08,
                                              ),
                                              Colors.black.withValues(
                                                alpha: 0.42,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (hasAudio)
                                      const Positioned(
                                        top: 10,
                                        right: 10,
                                        child: CircleAvatar(
                                          radius: 14,
                                          backgroundColor: Colors.white,
                                          child: Icon(
                                            Icons.graphic_eq_rounded,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Text(
                                            post.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.count, required this.label});
  final String count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          count,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.24)
              : Colors.white.withValues(alpha: 0.07),
          borderRadius: AppRadii.borderPill,
          border: Border.all(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.65)
                : AppColors.borderSubtle,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.26),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? AppColors.primaryBright : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primaryBright : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
