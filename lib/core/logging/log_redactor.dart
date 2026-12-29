/// Strips sensitive keys and values before logs leave the process.
final class LogRedactor {
  const LogRedactor();

  static const String redactedValue = '[REDACTED]';

  static final RegExp _sensitiveKeyPattern = RegExp(
    r'(password|passwd|secret|token|authorization|apikey|api_key|cookie|session|credential|push_token|message_body|body)',
    caseSensitive: false,
  );

  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );

  /// Returns a deep-redacted copy of [data] safe for logging or crash reports.
  Map<String, Object?> redactMap(Map<String, Object?> data) {
    final result = <String, Object?>{};
    for (final entry in data.entries) {
      if (_sensitiveKeyPattern.hasMatch(entry.key)) {
        result[entry.key] = redactedValue;
      } else {
        result[entry.key] = _redactValue(entry.value);
      }
    }
    return result;
  }

  /// Redacts inline bearer tokens from free-form text.
  String redactText(String text) {
    return text.replaceAll(_bearerPattern, 'Bearer $redactedValue');
  }

  Object? _redactValue(Object? value) {
    if (value is Map<String, Object?>) {
      return redactMap(value);
    }
    if (value is Map) {
      final normalized = <String, Object?>{
        for (final entry in value.entries) entry.key.toString(): entry.value,
      };
      return redactMap(normalized);
    }
    if (value is List) {
      return value.map(_redactValue).toList(growable: false);
    }
    if (value is String) {
      return redactText(value);
    }
    return value;
  }
}
