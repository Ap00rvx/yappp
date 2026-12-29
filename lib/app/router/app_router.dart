import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/components/app_avatar.dart';
import '../../shared/components/app_button.dart';
import '../../shared/components/glass_surface.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_routes.dart';

/// Creates the application [GoRouter].
///
/// Phase 3 will attach `refreshListenable` to `AuthBloc.stream` and enforce
/// auth + onboarding redirects for all protected routes and deep links.
GoRouter createAppRouter({
  String initialLocation = AppRoutes.homePath,
  Listenable? refreshListenable,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    routes: [
      GoRoute(
        path: AppRoutes.homePath,
        name: AppRoutes.homeName,
        builder: (context, state) => const _FoundationPreviewScreen(),
      ),
      GoRoute(
        path: AppRoutes.authPath,
        name: AppRoutes.authName,
        builder: (context, state) => const _AuthPlaceholderScreen(),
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

class _FoundationPreviewScreen extends StatelessWidget {
  const _FoundationPreviewScreen();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
                  const Row(
                    children: [
                      AppAvatar(
                        initials: 'YA',
                        size: 58,
                        showRing: true,
                        isOnline: true,
                      ),
                      SizedBox(width: AppSpacing.md),
                      AppAvatar(initials: 'AP', size: 46, isOnline: true),
                      SizedBox(width: AppSpacing.xs),
                      AppAvatar(initials: 'MK', size: 46),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('yappp', style: textTheme.displayLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Expressive social messaging. Dark-first, offline-aware, built on BLoC & Supabase.',
                    style: textTheme.bodyMedium,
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
                              'Phase 1 — Foundation ready',
                              style: textTheme.titleSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Design tokens, BLoC observer, get_it DI, redacted logging, typed failures, and GoRouter are active.',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Preview auth route',
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    onPressed: () => context.pushNamed(AppRoutes.authName),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Preview conversation route',
                    variant: AppButtonVariant.secondary,
                    expand: true,
                    onPressed: () => context.push(
                      AppRoutes.conversationLocation('demo-thread'),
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

class _AuthPlaceholderScreen extends StatelessWidget {
  const _AuthPlaceholderScreen();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Auth arrives in Phase 3', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Email + password and OTP/magic-link flows will live under features/auth.',
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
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
