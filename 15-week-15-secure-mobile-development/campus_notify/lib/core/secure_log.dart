import 'package:flutter/foundation.dart';

final _bearerToken = RegExp(
  r'(Bearer\s+)[A-Za-z0-9._~+/=-]+',
  caseSensitive: false,
);
final _jsonSecret = RegExp(
  r'("(?:access_token|refresh_token|id_token|password|api_key|key)"\s*:\s*")[^"]+',
  caseSensitive: false,
);
final _googleApiKey = RegExp(r'AIza[0-9A-Za-z_-]{20,}');
final _querySecret = RegExp(
  r'([?&](?:key|api_key|token|access_token|refresh_token)=)[^&\s]+',
  caseSensitive: false,
);
final _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

/// Menyamarkan token, email, API key, dan query sensitif sebelum ditulis ke log.
String redactSensitive(String input) {
  return input
      .replaceAllMapped(_bearerToken, (m) => '${m[1]}[REDACTED]')
      .replaceAllMapped(_jsonSecret, (m) => '${m[1]}[REDACTED]')
      .replaceAllMapped(_googleApiKey, (_) => '[REDACTED_KEY]')
      .replaceAllMapped(_querySecret, (m) => '${m[1]}[REDACTED]')
      .replaceAllMapped(_email, (_) => '[REDACTED_EMAIL]');
}

/// Log hanya aktif pada build debug dan selalu melewati [redactSensitive].
void safeLog(String message, {Object? error}) {
  if (!kDebugMode) return;
  final suffix = error == null ? '' : ' (${error.runtimeType})';
  debugPrint('${redactSensitive(message)}$suffix');
}
