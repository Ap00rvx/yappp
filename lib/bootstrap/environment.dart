/// Supported runtime environments for `yappp`.
///
/// Only [prod] is configured right now; additional environments can be added
/// when staging/dev projects are provisioned.
enum AppEnvironment {
  prod;

  static AppEnvironment parse(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'prod' || 'production' => AppEnvironment.prod,
      _ => throw FormatException(
        'Invalid APP_ENV "$raw". Only "prod" is currently supported.',
      ),
    };
  }

  bool get isProd => this == AppEnvironment.prod;
}

/// Immutable environment configuration loaded via `--dart-define-from-file`.
///
/// Never embed a Supabase `service_role` or `sb_secret_...` key here.
final class EnvironmentConfig {
  const EnvironmentConfig({
    this.environment = AppEnvironment.prod,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    this.authRedirectUrl = defaultAuthRedirectUrl,
    this.apiBaseUrl = '',
  });

  static const String defaultAuthRedirectUrl =
      'com.apurva.yapp.yappp://login-callback';

  /// Reads compile-time environment values (defaults to `prod`).
  ///
  /// When [requireBackendKeys] is `true`, throws [StateError] if
  /// `SUPABASE_URL` or `SUPABASE_PUBLISHABLE_KEY` are missing.
  factory EnvironmentConfig.fromDefines({bool requireBackendKeys = false}) {
    const rawEnv = String.fromEnvironment('APP_ENV', defaultValue: 'prod');
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabasePublishableKey = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
    );
    const authRedirectUrl = String.fromEnvironment(
      'AUTH_REDIRECT_URL',
      defaultValue: defaultAuthRedirectUrl,
    );
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

    final config = EnvironmentConfig(
      environment: AppEnvironment.parse(rawEnv),
      supabaseUrl: supabaseUrl.trim(),
      supabasePublishableKey: supabasePublishableKey.trim(),
      authRedirectUrl: authRedirectUrl.trim().isEmpty
          ? defaultAuthRedirectUrl
          : authRedirectUrl.trim(),
      apiBaseUrl: apiBaseUrl.trim(),
    );

    if (requireBackendKeys) {
      config.validateForBackend();
    }

    return config;
  }

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabasePublishableKey;
  final String authRedirectUrl;
  final String apiBaseUrl;

  bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  void validateForBackend() {
    final missing = <String>[];
    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabasePublishableKey.isEmpty) {
      missing.add('SUPABASE_PUBLISHABLE_KEY');
    }

    if (missing.isNotEmpty) {
      throw StateError(
        'Missing required environment keys: ${missing.join(', ')}. '
        'Pass --dart-define-from-file=env/prod.json when running the app.',
      );
    }

    final uri = Uri.tryParse(supabaseUrl);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      throw FormatException('Invalid SUPABASE_URL: "$supabaseUrl".');
    }
  }
}
