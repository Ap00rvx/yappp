/// Typed route paths and names for GoRouter.
final class AppRoutes {
  const AppRoutes._();

  static const String homePath = '/';
  static const String homeName = 'home';

  static const String onboardingPath = '/onboarding';
  static const String onboardingName = 'onboarding';

  static const String authPath = '/auth';
  static const String authName = 'auth';

  static const String conversationPath = '/conversations/:conversationId';
  static const String conversationName = 'conversation';

  static const String settingsPath = '/settings';
  static const String settingsName = 'settings';

  static const String postDetailPath = '/posts/:postId';
  static const String postDetailName = 'postDetail';

  static String postDetailLocation(String postId) => '/posts/$postId';

  static String conversationLocation(String conversationId) =>
      '/conversations/$conversationId';
}
