import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../bootstrap/dependency_injection.dart';
import '../../core/networking/request_manager/request_result.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/groups/presentation/screens/circle_info_screen.dart';
import '../../features/groups/presentation/screens/create_circle_screen.dart';
import '../../features/messaging/presentation/bloc/messaging_bloc.dart';
import '../../features/messaging/presentation/screens/chat_screen.dart';
import '../../features/notifications/presentation/bloc/notifications_bloc.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/posts/domain/entities/post.dart';
import '../../features/posts/domain/repositories/posts_repository.dart';
import '../../features/posts/presentation/screens/post_detail_screen.dart';
import '../../features/profile/domain/entities/user_profile.dart';
import '../../features/profile/presentation/screens/friend_profile_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../shell/home_shell_screen.dart';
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
        builder: (context, state) => const HomeShellScreen(),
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
        path: AppRoutes.settingsPath,
        name: AppRoutes.settingsName,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.notificationsPath,
        name: AppRoutes.notificationsName,
        builder: (context, state) => BlocProvider<NotificationsBloc>(
          create: (_) => sl<NotificationsBloc>(),
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.createCirclePath,
        name: AppRoutes.createCircleName,
        builder: (context, state) => const CreateCircleScreen(),
      ),
      GoRoute(
        path: AppRoutes.circleInfoPath,
        name: AppRoutes.circleInfoName,
        builder: (context, state) {
          final id = state.pathParameters['circleId'] ?? '';
          final title = state.extra is String
              ? state.extra! as String
              : 'Circle';
          return CircleInfoScreen(circleId: id, title: title);
        },
      ),
      GoRoute(
        path: AppRoutes.userProfilePath,
        name: AppRoutes.userProfileName,
        builder: (context, state) {
          final userId = state.pathParameters['userId'] ?? '';
          final initialProfile = state.extra is UserProfile
              ? state.extra! as UserProfile
              : null;
          return FriendProfileScreen(
            userId: userId,
            initialProfile: initialProfile,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.postDetailPath,
        name: AppRoutes.postDetailName,
        builder: (context, state) {
          final post = state.extra;
          if (post is Post) {
            final authState = authBloc.state;
            final currentUserId = authState is AuthAuthenticated
                ? authState.user.id
                : '';
            final isOwner = post.authorId == currentUserId;
            return PostDetailScreen(
              post: post,
              isOwner: isOwner,
              onEdit: sl.isRegistered<PostsRepository>()
                  ? (title, body) async {
                      final res = await sl<PostsRepository>().updatePost(
                        postId: post.id,
                        title: title,
                        body: body,
                      );
                      return res is RequestSuccess<Post> ? res.data : null;
                    }
                  : null,
              onDelete: sl.isRegistered<PostsRepository>()
                  ? () async {
                      final res = await sl<PostsRepository>().deletePost(
                        post.id,
                      );
                      return res is RequestSuccess<void>;
                    }
                  : null,
            );
          }
          return const HomeShellScreen();
        },
      ),
      GoRoute(
        path: AppRoutes.conversationPath,
        name: AppRoutes.conversationName,
        builder: (context, state) {
          final id = state.pathParameters['conversationId'] ?? 'unknown';
          final title = state.extra is String ? state.extra! as String : 'Chat';
          final authState = authBloc.state;
          final currentUserId = authState is AuthAuthenticated
              ? authState.user.id
              : '';

          return BlocProvider<MessagingBloc>(
            create: (_) => sl<MessagingBloc>(param1: id, param2: currentUserId),
            child: ChatScreen(
              conversationId: id,
              title: title,
              currentUserId: currentUserId,
            ),
          );
        },
      ),
    ],
  );
}
