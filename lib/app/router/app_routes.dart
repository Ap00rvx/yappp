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

  static const String notificationsPath = '/notifications';
  static const String notificationsName = 'notifications';

  static const String createCirclePath = '/circles/new';
  static const String createCircleName = 'createCircle';

  static const String circleInfoPath = '/circles/:circleId/info';
  static const String circleInfoName = 'circleInfo';

  static const String userProfilePath = '/users/:userId';
  static const String userProfileName = 'userProfile';

  static String postDetailLocation(String postId) => '/posts/$postId';
  static String circleInfoLocation(String circleId) =>
      '/circles/$circleId/info';
  static String userProfileLocation(String userId) => '/users/$userId';

  static String conversationLocation(String conversationId) =>
      '/conversations/$conversationId';
}
