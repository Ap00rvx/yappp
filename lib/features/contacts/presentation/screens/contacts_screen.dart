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
import '../../../../shared/components/app_text_field.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../bloc/contacts_bloc.dart';

/// People discovery & quick 1:1 thread launcher.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _searchController = TextEditingController();
  String? _userId;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _userId = authState.user.id;
      context.read<ContactsBloc>().add(
        ContactsSearchRequested(query: '', excludeUserId: authState.user.id),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) {
    final id = _userId;
    if (id != null) {
      context.read<ContactsBloc>().add(
        ContactsSearchRequested(query: query, excludeUserId: id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocListener<ConversationsBloc, ConversationsState>(
      listener: (context, state) {
        if (state is ConversationsLoaded && state.openedConversation != null) {
          final conv = state.openedConversation!;
          context.push(
            AppRoutes.conversationLocation(conv.id),
            extra: conv.displayTitle,
          );
        } else if (state is ConversationsFailureState) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(FailureMessageMapper.toUserMessage(state.failure)),
            ),
          );
        }
      },
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.connectAmbientGlow),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  Text('Connect', style: textTheme.displaySmall),
                  Text(
                    'Find friends and start a cozy thread',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _searchController,
                    hintText: 'Search by name or @username',
                    prefixIcon: Icons.search_rounded,
                    onChanged: _search,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(
                    child: BlocBuilder<ContactsBloc, ContactsState>(
                      builder: (context, state) {
                        if (state is ContactsLoading ||
                            state is ContactsInitial) {
                          return ListView.separated(
                            itemCount: 4,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (_, _) => const LoadingShimmer(
                              width: double.infinity,
                              height: 68,
                              borderRadius: AppRadii.borderLg,
                            ),
                          );
                        }

                        if (state is ContactsFailureState) {
                          return ErrorView(
                            message: FailureMessageMapper.toUserMessage(
                              state.failure,
                            ),
                            onRetry: () => _search(_searchController.text),
                          );
                        }

                        final profiles = (state as ContactsLoaded).profiles;
                        if (profiles.isEmpty) {
                          return Center(
                            child: GlassSurface(
                              glowColor: AppColors.secondary,
                              child: Text(
                                'No people found yet. Invite a friend to join yappp.',
                                style: textTheme.bodyMedium,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }

                        return ListView.separated(
                          itemCount: profiles.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final profile = profiles[index];
                            return GlassSurface(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              borderRadius: AppRadii.borderLg,
                              child: Row(
                                children: [
                                  AppAvatar(
                                    initials: profile.initials,
                                    isOnline: profile.isOnline,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          profile.effectiveName,
                                          style: textTheme.titleMedium,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (profile.username != null &&
                                            profile.username!.isNotEmpty)
                                          Text(
                                            '@${profile.username}',
                                            style: textTheme.labelSmall,
                                          ),
                                      ],
                                    ),
                                  ),
                                  IconButton.filledTonal(
                                    style: IconButton.styleFrom(
                                      backgroundColor: AppColors.secondary
                                          .withValues(alpha: 0.16),
                                      foregroundColor: AppColors.secondary,
                                    ),
                                    onPressed: () {
                                      final me = _userId;
                                      if (me == null) return;
                                      context.read<ConversationsBloc>().add(
                                        DirectConversationRequested(
                                          currentUserId: me,
                                          otherUserId: profile.id,
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
