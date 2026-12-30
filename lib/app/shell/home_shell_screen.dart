import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../bootstrap/dependency_injection.dart';
import '../../core/networking/connectivity/connectivity_monitor.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/realtime/realtime_manager.dart';
import '../../core/widgets/connectivity_banner.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/contacts/presentation/bloc/contacts_bloc.dart';
import '../../features/contacts/presentation/screens/contacts_screen.dart';
import '../../features/conversations/presentation/bloc/conversations_bloc.dart';
import '../../features/conversations/presentation/screens/conversations_screen.dart';
import '../../features/notifications/presentation/bloc/notifications_bloc.dart';
import '../../features/posts/presentation/bloc/posts_bloc.dart';
import '../../features/posts/presentation/screens/feed_screen.dart';
import '../../features/profile/presentation/bloc/profile_bloc.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../shared/components/foreground_notification_banner.dart';
import '../../shared/components/press_scale.dart';

/// Main authenticated shell featuring the floating 3-circle dock + charcoal `+`
/// action button matching the *Your Journey With Friends* concept.
class HomeShellScreen extends StatefulWidget {
  const HomeShellScreen({super.key});

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  int _tabIndex = 0;
  final FocusNode _composerFocusNode = FocusNode();
  NotificationsBloc? _notificationsBloc;
  StreamSubscription<Map<String, Object?>>? _notificationSub;
  Timer? _bannerTimer;
  Map<String, Object?>? _activeBanner;
  String? _userId;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _userId = authState.user.id;
      if (sl.isRegistered<NotificationsBloc>()) {
        _notificationsBloc = sl<NotificationsBloc>()
          ..add(NotificationsLoadRequested(authState.user.id));
      }
      if (sl.isRegistered<RealtimeManager>()) {
        final realtime = sl<RealtimeManager>();
        realtime.trackPresence(authState.user.id);
        _notificationSub = realtime
            .watchNotifications(authState.user.id)
            .listen(_onRealtimeNotification);
      }
      if (sl.isRegistered<NotificationService>()) {
        sl<NotificationService>().initialize();
      }
    }
  }

  void _onRealtimeNotification(Map<String, Object?> row) {
    final uid = _userId;
    if (uid != null) {
      _notificationsBloc?.add(NotificationsLoadRequested(uid));
    }
    if (!mounted) return;
    _bannerTimer?.cancel();
    setState(() => _activeBanner = row);
    _bannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _activeBanner = null);
    });
  }

  void _dismissBanner() {
    _bannerTimer?.cancel();
    if (mounted) setState(() => _activeBanner = null);
  }

  void _openBannerTarget(BuildContext context, Map<String, Object?> row) {
    final type = row['type'] as String? ?? '';
    final payload = row['payload'] is Map
        ? Map<String, Object?>.from(row['payload']! as Map)
        : const <String, Object?>{};
    final convId = payload['conversation_id'] as String?;
    _dismissBanner();
    if ((type == 'message' || type == 'group') &&
        convId != null &&
        convId.isNotEmpty) {
      context.push(
        AppRoutes.conversationLocation(convId),
        extra: payload['title'] as String?,
      );
    } else {
      context.push(AppRoutes.notificationsPath);
    }
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    unawaited(_notificationSub?.cancel());
    if (sl.isRegistered<RealtimeManager>()) {
      final uid = _userId;
      if (uid != null) {
        sl<RealtimeManager>().releaseNotifications(uid);
      }
      sl<RealtimeManager>().stopPresence();
    }
    _notificationsBloc?.close();
    _composerFocusNode.dispose();
    super.dispose();
  }

  void _focusPostComposer() {
    setState(() => _tabIndex = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _composerFocusNode.requestFocus();
    });
  }

  void _selectTab(BuildContext context, int index) {
    setState(() => _tabIndex = index);
    final authState = context.read<AuthBloc>().state;
    if (index == 0) {
      context.read<PostsBloc>().add(const PostsLoadRequested());
      if (authState is AuthAuthenticated) {
        context.read<ContactsBloc>().add(
          ContactsSearchRequested(query: '', excludeUserId: authState.user.id),
        );
      }
    } else if (index == 1 && authState is AuthAuthenticated) {
      context.read<ConversationsBloc>().add(
        ConversationsLoadRequested(authState.user.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<PostsBloc>(create: (_) => sl<PostsBloc>()),
        BlocProvider<ConversationsBloc>(create: (_) => sl<ConversationsBloc>()),
        BlocProvider<ContactsBloc>(create: (_) => sl<ContactsBloc>()),
        BlocProvider<ProfileBloc>(create: (_) => sl<ProfileBloc>()),
        if (_notificationsBloc != null)
          BlocProvider<NotificationsBloc>.value(value: _notificationsBloc!),
      ],
      child: Builder(
        builder: (context) => Scaffold(
          body: Stack(
            children: [
              Column(
                children: [
                  SafeArea(
                    bottom: false,
                    child: ConnectivityBanner(
                      monitor: sl<ConnectivityMonitor>(),
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _tabIndex,
                      children: [
                        FeedScreen(
                          onAddFriend: () => setState(() => _tabIndex = 2),
                          onOpenSearch: () => setState(() => _tabIndex = 2),
                          composerFocusNode: _composerFocusNode,
                        ),
                        ConversationsScreen(
                          onStartNewChat: () => setState(() => _tabIndex = 2),
                        ),
                        const ContactsScreen(),
                        const ProfileScreen(),
                      ],
                    ),
                  ),
                ],
              ),

              // Floating in-app foreground notification banner
              if (_activeBanner != null)
                Positioned(
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  top: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Builder(
                        builder: (innerContext) {
                          final row = _activeBanner!;
                          final type = row['type'] as String? ?? '';
                          final payload = row['payload'] is Map
                              ? Map<String, Object?>.from(
                                  row['payload']! as Map,
                                )
                              : const <String, Object?>{};
                          final (icon, title, body) = switch (type) {
                            'message' => (
                              Icons.chat_bubble_outline_rounded,
                              '${payload['title'] ?? payload['sender_name'] ?? 'New message'}',
                              '${payload['sender_name'] ?? 'Someone'}: ${payload['preview'] ?? 'Sent a note'}',
                            ),
                            'contact' => (
                              Icons.person_add_alt_1_outlined,
                              'Friend request',
                              '${payload['requester_name'] ?? 'Someone'} wants to connect',
                            ),
                            'group' => (
                              Icons.groups_2_outlined,
                              'Added to circle',
                              '${payload['actor_name'] ?? 'A friend'} added you to ${payload['title'] ?? 'a circle'}',
                            ),
                            _ => (
                              Icons.notifications_none_rounded,
                              'New activity',
                              'Tap to view your latest update',
                            ),
                          };
                          return ForegroundNotificationBanner(
                            title: title,
                            body: body,
                            icon: icon,
                            onTap: () => _openBannerTarget(innerContext, row),
                            onDismiss: _dismissBanner,
                          );
                        },
                      ),
                    ),
                  ),
                ),

              // Floating bottom dock: 3 circular buttons + standalone charcoal '+'
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            _DockCircleButton(
                              icon: Icons.view_quilt_rounded,
                              tooltip: 'Feed',
                              selected: _tabIndex == 0,
                              onTap: () => _selectTab(context, 0),
                            ),
                            const SizedBox(width: 8),
                            _DockCircleButton(
                              icon: Icons.chat_bubble_rounded,
                              tooltip: 'Chats',
                              selected: _tabIndex == 1,
                              onTap: () => _selectTab(context, 1),
                            ),
                            const SizedBox(width: 8),
                            _DockCircleButton(
                              icon: Icons.person_rounded,
                              tooltip: 'Profile',
                              selected: _tabIndex == 3,
                              onTap: () => _selectTab(context, 3),
                            ),
                          ],
                        ),
                        PressScale(
                          onTap: _focusPostComposer,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: AppColors.brandGradient,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.45,
                                  ),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockCircleButton extends StatelessWidget {
  const _DockCircleButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: PressScale(
        onTap: onTap,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primary.withValues(alpha: 0.24)
                    : Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? AppColors.primary.withValues(alpha: 0.72)
                      : Colors.white.withValues(alpha: 0.16),
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.30),
                          blurRadius: 18,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                icon,
                color: selected
                    ? AppColors.primaryBright
                    : AppColors.textSecondary,
                size: 22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
