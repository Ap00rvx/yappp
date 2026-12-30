import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../shared/components/app_button.dart';
import '../../../../shared/components/app_text_field.dart';
import '../../../../shared/components/press_scale.dart';
import '../../../../shared/enums/conversation_type.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../contacts/presentation/bloc/contacts_bloc.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../../../media/data/media_service.dart';
import '../../../posts/domain/entities/post.dart';
import '../../../posts/presentation/bloc/posts_bloc.dart';
import '../bloc/profile_bloc.dart';

enum _OwnProfileFilter { posts, media, voice }

/// Editorial obsidian-black & luminous-pink Profile tab matching the uploaded
/// reference: full-bleed fading hero avatar, `online ●` badge, Playfair
/// Display name, vertical-divider stats (**Posts | Friends | Circles**),
/// **My circles** cover strip, and **Post · Media · Voice** moments grid.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  String? _userId;
  bool _hydrated = false;
  bool _uploadingAvatar = false;
  _OwnProfileFilter _filter = _OwnProfileFilter.posts;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _userId = authState.user.id;
      context.read<ProfileBloc>().add(ProfileLoadRequested(authState.user.id));
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _save({String? avatarUrl}) {
    final id = _userId;
    if (id == null) return;
    context.read<ProfileBloc>().add(
      ProfileUpdateRequested(
        userId: id,
        displayName: _displayNameController.text,
        username: _usernameController.text,
        bio: _bioController.text,
        avatarUrl: avatarUrl,
      ),
    );
  }

  Future<void> _pickAndUploadAvatar() async {
    final id = _userId;
    if (id == null || _uploadingAvatar || !sl.isRegistered<MediaService>()) {
      return;
    }
    final media = await sl<MediaService>().pickImage(
      profile: MediaUploadProfile.avatar,
    );
    if (media == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    final result = await sl<MediaService>().uploadAvatar(
      userId: id,
      media: media,
    );
    if (!mounted) return;
    setState(() => _uploadingAvatar = false);

    switch (result) {
      case RequestSuccess(:final data):
        _save(avatarUrl: data);
      case RequestFailure(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FailureMessageMapper.toUserMessage(failure))),
        );
      case RequestCancelled():
        break;
    }
  }

  void _openEditSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Edit Profile',
                  style: Theme.of(sheetContext).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _displayNameController,
                  label: 'Display name',
                  hintText: 'Your name',
                  prefixIcon: Icons.badge_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: _usernameController,
                  label: 'Username',
                  hintText: 'handle',
                  prefixIcon: Icons.alternate_email_rounded,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: _bioController,
                  label: 'Bio',
                  hintText: 'A short line about you',
                  prefixIcon: Icons.auto_awesome_outlined,
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Save Changes',
                  expand: true,
                  onPressed: () {
                    _save();
                    Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: 'Sign Out',
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.read<AuthBloc>().add(const AuthSignOutRequested());
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final authState = context.watch<AuthBloc>().state;
    final authUser = authState is AuthAuthenticated ? authState.user : null;

    final postsState = context.watch<PostsBloc>().state;
    final myPosts = postsState.posts
        .where((p) => p.authorId == _userId)
        .toList(growable: false);
    final filtered = switch (_filter) {
      _OwnProfileFilter.posts => myPosts,
      _OwnProfileFilter.media =>
        myPosts
            .where((p) => p.imageUrl != null && p.imageUrl!.isNotEmpty)
            .toList(growable: false),
      _OwnProfileFilter.voice =>
        myPosts
            .where((p) => p.audioUrl != null && p.audioUrl!.isNotEmpty)
            .toList(growable: false),
    };

    final contactsState = context.watch<ContactsBloc>().state;
    final friendsCount = contactsState is ContactsLoaded
        ? contactsState.snapshot.acceptedFriends.length
        : 0;

    final convState = context.watch<ConversationsBloc>().state;
    final circles = convState is ConversationsLoaded
        ? convState.conversations
              .where((c) => c.type == ConversationType.group)
              .toList(growable: false)
        : const <Conversation>[];

    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state is ProfileLoaded && !_hydrated) {
          _hydrated = true;
          _displayNameController.text = state.profile.displayName;
          _usernameController.text = state.profile.username ?? '';
          _bioController.text = state.profile.bio;
        }
        if (state is ProfileLoaded && state.saved) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
        } else if (state is ProfileFailureState) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(FailureMessageMapper.toUserMessage(state.failure)),
            ),
          );
        }
      },
      builder: (context, state) {
        final profile = state is ProfileLoaded ? state.profile : null;
        final avatarUrl = profile?.avatarUrl;
        final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
        final displayName =
            profile?.effectiveName ?? authUser?.displayName ?? 'You';
        final handle = profile?.username;
        final bio = profile?.bio ?? '';

        return DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
          child: CustomScrollView(
            slivers: [
              // Editorial full-bleed hero avatar fading into obsidian
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 300,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (hasAvatar)
                        Image.network(avatarUrl, fit: BoxFit.cover)
                      else
                        DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF3A162B),
                                Color(0xFF170B14),
                                AppColors.surfaceVoid,
                              ],
                            ),
                          ),
                          child: Center(
                            child: Text(
                              profile?.initials ?? authUser?.initials ?? 'YA',
                              style: textTheme.displayLarge?.copyWith(
                                fontSize: 64,
                                color: AppColors.primary.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Smooth bottom fade into obsidian canvas
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.48, 1.0],
                            colors: [
                              Color(0x55070609),
                              Color(0x33070609),
                              Color(0xFF070609),
                            ],
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Online indicator pill
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: AppRadii.borderPill,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'online',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(
                                      Icons.circle,
                                      size: 8,
                                      color: AppColors.online,
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  _HeroIconButton(
                                    icon: _uploadingAvatar
                                        ? Icons.hourglass_top_rounded
                                        : Icons.camera_alt_outlined,
                                    tooltip: 'Change photo',
                                    onPressed: _uploadingAvatar
                                        ? () {}
                                        : _pickAndUploadAvatar,
                                  ),
                                  const SizedBox(width: 8),
                                  _HeroIconButton(
                                    icon: Icons.settings_outlined,
                                    tooltip: 'Settings',
                                    onPressed: () =>
                                        context.push(AppRoutes.settingsPath),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Name + handle + edit button anchored at bottom
                      Positioned(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        bottom: 8,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: textTheme.displaySmall?.copyWith(
                                      fontSize: 32,
                                      color: AppColors.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (handle != null && handle.isNotEmpty)
                                    Text(
                                      '@$handle',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: AppColors.primaryBright,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            _HeroIconButton(
                              icon: Icons.edit_outlined,
                              tooltip: 'Edit profile',
                              onPressed: _openEditSheet,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  110,
                ),
                sliver: SliverList.list(
                  children: [
                    // Vertical-divider stats strip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _StatColumn(
                              value: '${myPosts.length}',
                              label: 'Posts',
                            ),
                          ),
                          _StatDivider(),
                          Expanded(
                            child: _StatColumn(
                              value: '$friendsCount',
                              label: 'Friends',
                            ),
                          ),
                          _StatDivider(),
                          Expanded(
                            child: _StatColumn(
                              value: '${circles.length}',
                              label: 'Circles',
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (bio.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        bio,
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.textPrimary,
                          height: 1.45,
                        ),
                      ),
                    ],

                    // My circles strip
                    if (circles.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('My circles', style: textTheme.titleLarge),
                          TextButton(
                            onPressed: () =>
                                context.push(AppRoutes.createCirclePath),
                            child: const Text('New'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SizedBox(
                        height: 102,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: circles.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final circle = circles[index];
                            final tint =
                                AppColors.postCardPalette[index %
                                    AppColors.postCardPalette.length];
                            return PressScale(
                              onTap: () => context.push(
                                AppRoutes.conversationLocation(circle.id),
                                extra: circle.displayTitle,
                              ),
                              child: SizedBox(
                                width: 82,
                                child: Column(
                                  children: [
                                    Container(
                                      width: 74,
                                      height: 74,
                                      decoration: BoxDecoration(
                                        color: tint,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        circle.initials,
                                        style: textTheme.titleMedium?.copyWith(
                                          color: AppColors.primaryBright,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      circle.displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.textPrimary,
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

                    // Post · Media · Voice filter pills
                    const SizedBox(height: AppSpacing.lg),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _GlassFilterPill(
                            icon: Icons.photo_outlined,
                            label: 'Post',
                            selected: _filter == _OwnProfileFilter.posts,
                            onTap: () => setState(
                              () => _filter = _OwnProfileFilter.posts,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _GlassFilterPill(
                            icon: Icons.perm_media_outlined,
                            label: 'Media',
                            selected: _filter == _OwnProfileFilter.media,
                            onTap: () => setState(
                              () => _filter = _OwnProfileFilter.media,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _GlassFilterPill(
                            icon: Icons.graphic_eq_rounded,
                            label: 'Voice',
                            selected: _filter == _OwnProfileFilter.voice,
                            onTap: () => setState(
                              () => _filter = _OwnProfileFilter.voice,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (filtered.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Text(
                          'No moments here yet. Share one from the Feed.',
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
                        itemBuilder: (context, index) =>
                            _ProfileMomentCard(post: filtered[index]),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroIconButton extends StatelessWidget {
  const _HeroIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.textPrimary, size: 20),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          value,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: Colors.white.withValues(alpha: 0.14),
    );
  }
}

class _GlassFilterPill extends StatelessWidget {
  const _GlassFilterPill({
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
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.24)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: AppRadii.borderPill,
          border: Border.all(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.65)
                : AppColors.borderSubtle,
          ),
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

class _ProfileMomentCard extends StatelessWidget {
  const _ProfileMomentCard({required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bg =
        AppColors.postCardPalette[post.cardColorIndex %
            AppColors.postCardPalette.length];
    final hasImg = post.imageUrl != null && post.imageUrl!.isNotEmpty;
    final hasAudio = post.audioUrl != null && post.audioUrl!.isNotEmpty;

    return PressScale(
      onTap: () =>
          context.push(AppRoutes.postDetailLocation(post.id), extra: post),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImg)
              Image.network(post.imageUrl!, fit: BoxFit.cover)
            else
              DecoratedBox(decoration: BoxDecoration(color: bg)),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x14000000), Color(0xA6070609)],
                  ),
                ),
              ),
            ),
            if (hasAudio)
              Positioned(
                top: 10,
                right: 10,
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.black.withValues(alpha: 0.55),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    size: 16,
                    color: AppColors.primaryBright,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    post.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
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
  }
}
