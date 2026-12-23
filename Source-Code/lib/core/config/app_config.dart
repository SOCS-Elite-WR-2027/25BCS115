import 'package:flutter/foundation.dart';

/// Environment-based configuration for AccessAudit.
///
/// Supply the backend URL at build time via:
///   flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com
class AppConfig {
  AppConfig._();

  static const String appName = 'AccessAudit';
  static const String appVersion = '1.0.0';

  /// Compiled-in API URL from `--dart-define=API_BASE_URL=...`.
  /// In release builds, this must never default to localhost.
  static const String _envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Default API base URL used before the user overrides it in Settings.
  static String get defaultApiBaseUrl {
    if (_envApiBaseUrl.trim().isNotEmpty) {
      return _normalizeBaseUrl(_envApiBaseUrl);
    }
    if (kReleaseMode) {
      return 'https://api.accessaudit.example';
    }
    // In debug mode on Android emulator, 10.0.2.2 reaches the host machine;
    // on web/desktop debug, default to an explicit placeholder.
    return 'https://api.accessaudit.example';
  }

  static const int defaultTimeoutSeconds = 45;

  static const String disclaimer =
      'AccessAudit provides an automated and heuristic WCAG 2.2 AA assessment '
      'with manual-review guidance. It is not an official WCAG conformance '
      'certification.';

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static bool isConfiguredPlaceholder(String url) {
    return url.contains('api.accessaudit.example');
  }
}
