/// Typed route paths and names for GoRouter.
final class AppRoutes {
  const AppRoutes._();

  static const String homePath = '/';
  static const String homeName = 'home';

  static const String authPath = '/auth';
  static const String authName = 'auth';

  static const String conversationPath = '/conversations/:conversationId';
  static const String conversationName = 'conversation';

  static String conversationLocation(String conversationId) =>
      '/conversations/$conversationId';
}
