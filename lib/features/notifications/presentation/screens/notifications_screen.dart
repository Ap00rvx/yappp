import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../contacts/domain/repositories/friends_repository.dart';
import '../../../contacts/presentation/bloc/contacts_bloc.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../../domain/entities/app_notification.dart';
import '../bloc/notifications_bloc.dart';

/// Unified Notification Center for friend requests and circle invites.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String? _userId;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _userId = authState.user.id;
      context.read<NotificationsBloc>().add(
        NotificationsLoadRequested(authState.user.id),
      );
    }
  }

  void _reload() {
    final id = _userId;
    if (id != null) {
      context.read<NotificationsBloc>().add(NotificationsLoadRequested(id));
    }
  }

  Future<void> _acceptRequest(AppNotification item) async {
    final requesterId = item.requesterId;
    if (requesterId == null || !sl.isRegistered<FriendsRepository>()) return;
    final res = await sl<FriendsRepository>().acceptRequest(
      requesterId: requesterId,
    );
    if (!mounted) return;
    switch (res) {
      case RequestSuccess():
        context.read<NotificationsBloc>().add(
          NotificationMarkReadRequested(item.id),
        );
        if (_userId != null) {
          context.read<ContactsBloc>().add(
            ContactsSearchRequested(query: '', excludeUserId: _userId!),
          );
          _reload();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Friend request accepted.')),
        );
      case RequestFailure(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FailureMessageMapper.toUserMessage(failure))),
        );
      case RequestCancelled():
        break;
    }
  }

  Future<void> _declineRequest(AppNotification item) async {
    final me = _userId;
    final requesterId = item.requesterId;
    if (me == null ||
        requesterId == null ||
        !sl.isRegistered<FriendsRepository>()) {
      return;
    }
    await sl<FriendsRepository>().removeOrCancel(
      currentUserId: me,
      otherUserId: requesterId,
    );
    if (!mounted) return;
    context.read<NotificationsBloc>().add(
      NotificationMarkReadRequested(item.id),
    );
    context.read<ContactsBloc>().add(
      ContactsSearchRequested(query: '', excludeUserId: me),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        actions: [
          if (_userId != null)
            TextButton(
              onPressed: () => context.read<NotificationsBloc>().add(
                NotificationsMarkAllReadRequested(_userId!),
              ),
              child: const Text('Mark read'),
            ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
        child: BlocBuilder<NotificationsBloc, NotificationsState>(
          builder: (context, state) {
            if (state.isLoading && state.items.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.failure != null && state.items.isEmpty) {
              return ErrorView(
                message: FailureMessageMapper.toUserMessage(state.failure!),
                onRetry: _reload,
              );
            }
            if (state.items.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: GlassSurface(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.notifications_none_rounded,
                          size: 32,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text('All quiet here', style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'Friend requests and circle invites will show up here.',
                          style: textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => _reload(),
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: state.items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final item = state.items[index];
                  return GlassSurface(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    borderRadius: AppRadii.borderLg,
                    borderColor: item.isUnread
                        ? AppColors.primary.withValues(alpha: 0.35)
                        : AppColors.borderSubtle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              switch (item.type) {
                                AppNotificationType.contact =>
                                  Icons.person_add_alt_1_outlined,
                                AppNotificationType.group =>
                                  Icons.groups_2_outlined,
                                _ => Icons.notifications_none_rounded,
                              },
                              size: 20,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                item.title,
                                style: textTheme.titleSmall,
                              ),
                            ),
                            if (item.isUnread)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        if (item.type == AppNotificationType.contact &&
                            item.isUnread) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () => _declineRequest(item),
                                child: const Text('Decline'),
                              ),
                              const SizedBox(width: 6),
                              FilledButton(
                                onPressed: () => _acceptRequest(item),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.charcoal,
                                  foregroundColor: Colors.white,
                                  shape: const StadiumBorder(),
                                  minimumSize: const Size(0, 34),
                                ),
                                child: const Text('Accept'),
                              ),
                            ],
                          ),
                        ] else if (item.type == AppNotificationType.group &&
                            item.conversationId != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () async {
                                final notificationsBloc = context
                                    .read<NotificationsBloc>();
                                final conversationsBloc = context
                                    .read<ConversationsBloc>();
                                notificationsBloc.add(
                                  NotificationMarkReadRequested(item.id),
                                );
                                await context.push(
                                  AppRoutes.conversationLocation(
                                    item.conversationId!,
                                  ),
                                  extra: item.payload['title'] as String?,
                                );
                                if (!mounted) return;
                                _reload();
                                if (_userId != null) {
                                  conversationsBloc.add(
                                    ConversationsLoadRequested(_userId!),
                                  );
                                }
                              },
                              child: const Text('Open Circle'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
