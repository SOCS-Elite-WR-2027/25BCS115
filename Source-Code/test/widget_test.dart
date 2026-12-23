import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:access_audit/core/config/app_config.dart';
import 'package:access_audit/core/utils/url_validator.dart';

void main() {
  test('AppConfig uses non-localhost production default', () {
    expect(AppConfig.appName, 'AccessAudit');
    expect(AppConfig.defaultApiBaseUrl.contains('localhost'), isFalse);
    expect(AppConfig.defaultApiBaseUrl.startsWith('https://'), isTrue);
  });

  test('UrlValidator accepts valid website URLs', () {
    expect(UrlValidator.validateTargetUrl('https://example.com'), isNull);
    expect(UrlValidator.validateTargetUrl('example.com'), isNull);
    expect(UrlValidator.validateTargetUrl(''), isNotNull);
    expect(UrlValidator.validateTargetUrl('ftp://example.com'), isNotNull);
  });

  test('UrlValidator validates API base URL', () {
    expect(UrlValidator.validateApiBaseUrl('https://api.example.com'), isNull);
    expect(UrlValidator.validateApiBaseUrl('http://10.0.2.2:8000'), isNull);
    expect(UrlValidator.validateApiBaseUrl('not-a-url'), isNotNull);
  });
}

