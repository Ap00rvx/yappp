import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/realtime/realtime_manager.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_shimmer.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../../shared/enums/conversation_type.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../bloc/conversations_bloc.dart';

enum _InboxTab { direct, circles }

/// Calm inbox screen with a **`Direct` · `Circles`** segmented pill switcher.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, this.onStartNewChat});

  final VoidCallback? onStartNewChat;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  String? _userId;
  _InboxTab _tab = _InboxTab.direct;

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

    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
      child: SafeArea(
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
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      if (_tab == _InboxTab.circles) {
                        await context.push(AppRoutes.createCirclePath);
                        if (mounted) _reload();
                      } else {
                        widget.onStartNewChat?.call();
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primarySoft,
                      foregroundColor: AppColors.primary,
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(
                      _tab == _InboxTab.circles
                          ? Icons.groups_2_outlined
                          : Icons.edit_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _tab == _InboxTab.circles ? 'New Circle' : 'New',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: AppRadii.borderPill,
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    for (final entry in const [
                      (_InboxTab.direct, 'Direct'),
                      (_InboxTab.circles, 'Circles'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = entry.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _tab == entry.$1
                                  ? AppColors.primary.withValues(alpha: 0.24)
                                  : Colors.transparent,
                              borderRadius: AppRadii.borderPill,
                              border: _tab == entry.$1
                                  ? Border.all(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.55,
                                      ),
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              entry.$2,
                              style: textTheme.labelLarge?.copyWith(
                                color: _tab == entry.$1
                                    ? AppColors.primaryBright
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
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
                    final targetType = _tab == _InboxTab.circles
                        ? ConversationType.group
                        : ConversationType.direct;
                    final filtered = loaded.conversations
                        .where((c) => c.type == targetType)
                        .toList(growable: false);

                    if (filtered.isEmpty) {
                      return Center(
                        child: GlassSurface(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _tab == _InboxTab.circles
                                    ? Icons.groups_2_outlined
                                    : Icons.chat_bubble_outline_rounded,
                                size: 32,
                                color: AppColors.primary,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                _tab == _InboxTab.circles
                                    ? 'No circles yet'
                                    : 'No conversations yet',
                                style: textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                _tab == _InboxTab.circles
                                    ? 'Create a circle with your accepted friends.'
                                    : 'Hop over to Connect to add a friend and say hi.',
                                style: textTheme.bodyMedium,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () async => _reload(),
                      child: ListView.separated(
                        padding: const EdgeInsets.only(bottom: 100),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final conversation = filtered[index];
                          return GlassSurface(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            borderRadius: AppRadii.borderLg,
                            child: InkWell(
                              borderRadius: AppRadii.borderLg,
                              onTap: () async {
                                await context.push(
                                  AppRoutes.conversationLocation(
                                    conversation.id,
                                  ),
                                  extra: conversation.displayTitle,
                                );
                                if (mounted) _reload();
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Row(
                                  children: [
                                    StreamBuilder<Set<String>>(
                                      stream: sl.isRegistered<RealtimeManager>()
                                          ? sl<RealtimeManager>().onlineUserIds
                                          : const Stream<Set<String>>.empty(),
                                      initialData:
                                          sl.isRegistered<RealtimeManager>()
                                          ? sl<RealtimeManager>()
                                                .currentOnlineUserIds
                                          : const <String>{},
                                      builder: (context, snapshot) {
                                        final otherId =
                                            conversation.otherUser?.id;
                                        final isOnline =
                                            (conversation.otherUser?.isOnline ??
                                                false) ||
                                            (otherId != null &&
                                                (snapshot.data?.contains(
                                                      otherId,
                                                    ) ??
                                                    false));
                                        return AppAvatar(
                                          initials: conversation.initials,
                                          imageProvider:
                                              conversation.avatarUrl != null &&
                                                  conversation
                                                      .avatarUrl!
                                                      .isNotEmpty
                                              ? NetworkImage(
                                                  conversation.avatarUrl!,
                                                )
                                              : null,
                                          showRing: conversation.isPinned,
                                          isOnline: isOnline,
                                        );
                                      },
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
                                    if (conversation.type ==
                                        ConversationType.group)
                                      IconButton(
                                        tooltip: 'Circle info',
                                        onPressed: () async {
                                          await context.push(
                                            AppRoutes.circleInfoLocation(
                                              conversation.id,
                                            ),
                                            extra: conversation.displayTitle,
                                          );
                                          if (mounted) _reload();
                                        },
                                        icon: const Icon(
                                          Icons.info_outline_rounded,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                      )
                                    else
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
    );
  }
}
