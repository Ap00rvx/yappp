import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
import '../../features/posts/presentation/bloc/posts_bloc.dart';
import '../../features/posts/presentation/screens/feed_screen.dart';
import '../../features/profile/presentation/bloc/profile_bloc.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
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

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated && sl.isRegistered<RealtimeManager>()) {
      sl<RealtimeManager>().trackPresence(authState.user.id);
    }
    if (authState is AuthAuthenticated &&
        sl.isRegistered<NotificationService>()) {
      sl<NotificationService>().initialize();
    }
  }

  @override
  void dispose() {
    if (sl.isRegistered<RealtimeManager>()) {
      sl<RealtimeManager>().stopPresence();
    }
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
