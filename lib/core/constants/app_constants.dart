/// Application-wide constants shared across layers.
final class AppConstants {
  const AppConstants._();

  static const String appName = 'yappp';
  static const Duration defaultRequestTimeout = Duration(seconds: 15);
  static const Duration shortGracePeriod = Duration(seconds: 5);
  static const int defaultPageSize = 30;
}
