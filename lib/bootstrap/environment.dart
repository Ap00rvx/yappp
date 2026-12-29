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
/// Never embed a Supabase `service_role` key here.
final class EnvironmentConfig {
  const EnvironmentConfig({
    this.environment = AppEnvironment.prod,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.apiBaseUrl = '',
  });

  /// Reads compile-time environment values (defaults to `prod`).
  ///
  /// When [requireBackendKeys] is `true`, throws [StateError] if
  /// `SUPABASE_URL` or `SUPABASE_ANON_KEY` are missing.
  factory EnvironmentConfig.fromDefines({bool requireBackendKeys = false}) {
    const rawEnv = String.fromEnvironment('APP_ENV', defaultValue: 'prod');
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

    final config = EnvironmentConfig(
      environment: AppEnvironment.parse(rawEnv),
      supabaseUrl: supabaseUrl.trim(),
      supabaseAnonKey: supabaseAnonKey.trim(),
      apiBaseUrl: apiBaseUrl.trim(),
    );

    if (requireBackendKeys) {
      config.validateForBackend();
    }

    return config;
  }

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String apiBaseUrl;

  bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  void validateForBackend() {
    final missing = <String>[];
    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabaseAnonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');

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
