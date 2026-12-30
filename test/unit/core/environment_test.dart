import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/bootstrap/environment.dart';

void main() {
  group('AppEnvironment', () {
    test('parses prod and production', () {
      expect(AppEnvironment.parse('prod'), AppEnvironment.prod);
      expect(AppEnvironment.parse(' PRODUCTION '), AppEnvironment.prod);
    });

    test('rejects unsupported environments', () {
      expect(() => AppEnvironment.parse('dev'), throwsFormatException);
      expect(() => AppEnvironment.parse('staging'), throwsFormatException);
    });
  });

  group('EnvironmentConfig', () {
    test('fromDefines defaults to prod without requiring keys', () {
      final config = EnvironmentConfig.fromDefines();
      expect(config.environment, AppEnvironment.prod);
      expect(config.environment.isProd, isTrue);
      expect(config.authRedirectUrl, EnvironmentConfig.defaultAuthRedirectUrl);
    });

    test('validateForBackend throws StateError when keys are missing', () {
      const config = EnvironmentConfig(
        supabaseUrl: '',
        supabasePublishableKey: '',
      );
      expect(config.validateForBackend, throwsStateError);
    });

    test('validateForBackend throws FormatException on invalid URL', () {
      const config = EnvironmentConfig(
        supabaseUrl: 'not-a-url',
        supabasePublishableKey: 'sb_publishable_test',
      );
      expect(config.validateForBackend, throwsFormatException);
    });

    test('validateForBackend succeeds for valid prod config', () {
      const config = EnvironmentConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_test',
      );
      expect(config.hasSupabaseConfig, isTrue);
      expect(config.validateForBackend, returnsNormally);
    });
  });
}
