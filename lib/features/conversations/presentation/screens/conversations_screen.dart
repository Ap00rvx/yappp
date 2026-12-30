import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_shimmer.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../bloc/conversations_bloc.dart';

/// Calm pastel inbox screen listing active circles and 1:1 conversations.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, this.onStartNewChat});

  final VoidCallback? onStartNewChat;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  String? _userId;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _userId = authState.user.id;
      context.read<ConversationsBloc>().add(
        ConversationsLoadRequested(authState.user.id),
      );
    }
  }

  void _reload() {
    final id = _userId;
    if (id != null) {
      context.read<ConversationsBloc>().add(ConversationsLoadRequested(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppColors.chatAmbientGlow),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Chat', style: textTheme.displaySmall),
                        Text(
                          'Your quiet circles & threads',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    IconButton.filledTonal(
                      onPressed: widget.onStartNewChat,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.18,
                        ),
                        foregroundColor: AppColors.primaryBright,
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: BlocBuilder<ConversationsBloc, ConversationsState>(
                    builder: (context, state) {
                      if (state is ConversationsLoading ||
                          state is ConversationsInitial) {
                        return ListView.separated(
                          itemCount: 4,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (_, _) => const LoadingShimmer(
                            width: double.infinity,
                            height: 76,
                            borderRadius: AppRadii.borderXl,
                          ),
                        );
                      }

                      if (state is ConversationsFailureState) {
                        return ErrorView(
                          message: FailureMessageMapper.toUserMessage(
                            state.failure,
                          ),
                          onRetry: _reload,
                        );
                      }

                      final loaded = state as ConversationsLoaded;
                      if (loaded.conversations.isEmpty) {
                        return Center(
                          child: GlassSurface(
                            glowColor: AppColors.primary,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 32,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'No conversations yet',
                                  style: textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  'Hop over to Connect to find a friend and say hi.',
                                  style: textTheme.bodyMedium,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: () async => _reload(),
                        child: ListView.separated(
                          itemCount: loaded.conversations.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final conversation = loaded.conversations[index];
                            return GlassSurface(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              borderRadius: AppRadii.borderLg,
                              child: InkWell(
                                borderRadius: AppRadii.borderLg,
                                onTap: () => context.push(
                                  AppRoutes.conversationLocation(
                                    conversation.id,
                                  ),
                                  extra: conversation.displayTitle,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Row(
                                    children: [
                                      AppAvatar(
                                        initials: conversation.initials,
                                        showRing: conversation.isPinned,
                                        isOnline:
                                            conversation.otherUser?.isOnline ??
                                            false,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              conversation.displayTitle,
                                              style: textTheme.titleMedium,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              conversation.lastMessagePreview ??
                                                  'Tap to open this thread',
                                              style: textTheme.bodyMedium,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
