import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_event.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../shared/components/app_avatar.dart';
import '../../shared/components/app_button.dart';
import '../../shared/components/glass_surface.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_routes.dart';
import 'go_router_refresh_stream.dart';

/// Creates the auth-aware application [GoRouter].
GoRouter createAppRouter({
  required AuthBloc authBloc,
  String initialLocation = AppRoutes.homePath,
}) {
  final refreshListenable = GoRouterRefreshStream(authBloc.stream);

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final isAuthed = authBloc.state.isAuthenticated;
      final loc = state.matchedLocation;
      final isPublic =
          loc == AppRoutes.authPath || loc == AppRoutes.onboardingPath;

      if (!isAuthed && !isPublic) {
        return AppRoutes.onboardingPath;
      }
      if (isAuthed && isPublic) {
        return AppRoutes.homePath;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.homePath,
        name: AppRoutes.homeName,
        builder: (context, state) => const _HomePlaceholderScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboardingPath,
        name: AppRoutes.onboardingName,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.authPath,
        name: AppRoutes.authName,
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: AppRoutes.conversationPath,
        name: AppRoutes.conversationName,
        builder: (context, state) {
          final id = state.pathParameters['conversationId'] ?? 'unknown';
          return _ConversationPlaceholderScreen(conversationId: id);
        },
      ),
    ],
  );
}

class _HomePlaceholderScreen extends StatelessWidget {
  const _HomePlaceholderScreen();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final authState = context.watch<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned(
            top: -120,
            left: -80,
            right: -80,
            height: 360,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.heroAmbientGlow),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Row(
                    children: [
                      AppAvatar(
                        initials: user?.initials ?? 'YA',
                        size: 58,
                        showRing: true,
                        isOnline: true,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName?.isNotEmpty == true
                                  ? user!.displayName!
                                  : (user?.email ?? 'yappp user'),
                              style: textTheme.headlineSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              user?.email ?? '',
                              style: textTheme.bodyMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  GlassSurface(
                    glowColor: AppColors.primary,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.online,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Phase 3 — Backend foundation ready',
                              style: textTheme.titleSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Authenticated via AuthBloc + SupabaseGateway. Conversations & messaging arrive in Phase 4.',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Preview conversation route',
                    icon: Icons.chat_bubble_outline_rounded,
                    expand: true,
                    onPressed: () => context.push(
                      AppRoutes.conversationLocation('demo-thread'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Sign out',
                    variant: AppButtonVariant.secondary,
                    expand: true,
                    onPressed: () => context.read<AuthBloc>().add(
                      const AuthSignOutRequested(),
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationPlaceholderScreen extends StatelessWidget {
  const _ConversationPlaceholderScreen({required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Thread: $conversationId')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'Messaging & Realtime arrive in Phases 4–5.',
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
