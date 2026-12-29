import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/core/logging/app_logger.dart';
import 'package:yappp/core/logging/log_redactor.dart';

void main() {
  group('LogRedactor', () {
    const redactor = LogRedactor();

    test('redacts sensitive keys recursively', () {
      final redacted = redactor.redactMap({
        'operation': 'auth.signIn',
        'password': 'super-secret-password',
        'accessToken': 'jwt-token',
        'nested': {
          'authorization': 'Bearer abc.def.ghi',
          'message_body': 'private chat text',
          'status': 200,
        },
        'items': [
          {'api_key': 'secret', 'ok': true},
        ],
      });

      expect(redacted['operation'], 'auth.signIn');
      expect(redacted['password'], LogRedactor.redactedValue);
      expect(redacted['accessToken'], LogRedactor.redactedValue);

      final nested = redacted['nested']! as Map<String, Object?>;
      expect(nested['authorization'], LogRedactor.redactedValue);
      expect(nested['message_body'], LogRedactor.redactedValue);
      expect(nested['status'], 200);

      final items = redacted['items']! as List<Object?>;
      final firstItem = items.first! as Map<String, Object?>;
      expect(firstItem['api_key'], LogRedactor.redactedValue);
      expect(firstItem['ok'], isTrue);
    });

    test('redacts inline bearer tokens from free-form text', () {
      final result = redactor.redactText(
        'Header: Bearer eyJhbGciOiJIUzI1NiJ9.abc',
      );
      expect(result, 'Header: Bearer ${LogRedactor.redactedValue}');
    });
  });

  group('AppLogger', () {
    test('respects minLevel and writes redacted data to sink', () {
      final lines = <String>[];
      final logger = AppLogger(minLevel: LogLevel.info, sink: lines.add);

      logger
        ..debug('hidden debug message')
        ..info('visible info', tag: 'net', data: {'token': 'secret-123'});

      expect(lines, hasLength(1));
      expect(lines.first, contains('[INFO][net] visible info'));
      expect(lines.first, contains(LogRedactor.redactedValue));
      expect(lines.first, isNot(contains('secret-123')));
    });
  });
}
