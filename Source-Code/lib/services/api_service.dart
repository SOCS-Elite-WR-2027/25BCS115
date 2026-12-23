import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/scan_models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// REST API client for communicating with the FastAPI AccessAudit backend.
class ApiService {
  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  String _clean(String baseUrl) {
    final trimmed = baseUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  Future<HealthStatus> checkHealth(
    String baseUrl, {
    int timeoutSeconds = 8,
  }) async {
    final uri = Uri.parse('${_clean(baseUrl)}/api/v1/health');
    try {
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(Duration(seconds: timeoutSeconds));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final deps = data['dependencies'] as Map<String, dynamic>? ?? const {};
        return HealthStatus(
          healthy: data['status'] == 'ok',
          service: data['service'] as String? ?? 'AccessAudit API',
          version: data['version'] as String? ?? '',
          playwrightReady: deps['playwright'] == true,
          reportlabReady: deps['reportlab'] == true,
          axeReady: deps['axe_core'] == true,
        );
      }
      return HealthStatus(
        healthy: false,
        error: 'Backend responded with HTTP ${res.statusCode}.',
      );
    } on TimeoutException {
      return const HealthStatus(
        healthy: false,
        error: 'Connection timed out reaching the backend.',
      );
    } catch (e) {
      return HealthStatus(
        healthy: false,
        error: 'Cannot reach backend ($baseUrl). Check network and Settings.',
      );
    }
  }

  Future<ScanDetail> startScan(
    String baseUrl, {
    required String targetUrl,
    bool checkKeyboard = true,
    int timeoutSeconds = 45,
  }) async {
    final uri = Uri.parse('${_clean(baseUrl)}/api/v1/scans');
    try {
      final res = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'url': targetUrl,
              'check_keyboard': checkKeyboard,
              'timeout_seconds': timeoutSeconds.clamp(10, 120),
            }),
          )
          .timeout(Duration(seconds: timeoutSeconds + 20));

      if (res.statusCode == 201 || res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ScanDetail.fromJson(data);
      }

      throw ApiException(
        _extractError(res.body, 'Scan failed (HTTP ${res.statusCode}).'),
        statusCode: res.statusCode,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'The scan timed out. Try a faster page or increase the timeout in Settings.',
      );
    } catch (_) {
      throw ApiException(
        'Unable to connect to the AccessAudit backend at $baseUrl. '
        'Ensure the FastAPI server is deployed and reachable.',
      );
    }
  }

  Future<List<ScanSummary>> listScans(
    String baseUrl, {
    String? search,
    String sort = 'created_at',
    String order = 'desc',
    int limit = 50,
    int timeoutSeconds = 15,
  }) async {
    final query = <String, String>{
      'sort': sort,
      'order': order,
      'limit': '$limit',
    };
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final uri = Uri.parse('${_clean(baseUrl)}/api/v1/scans')
        .replace(queryParameters: query);

    try {
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(Duration(seconds: timeoutSeconds));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final items = data['items'] as List<dynamic>? ?? const [];
        return items
            .map((e) => ScanSummary.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      throw ApiException(
        _extractError(res.body, 'Failed to fetch scan history.'),
        statusCode: res.statusCode,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Could not load scan history from backend.',
      );
    }
  }

  Future<ScanDetail> getScanDetail(
    String baseUrl,
    String scanId, {
    int timeoutSeconds = 15,
  }) async {
    final uri = Uri.parse('${_clean(baseUrl)}/api/v1/scans/$scanId');
    try {
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(Duration(seconds: timeoutSeconds));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return ScanDetail.fromJson(data);
      }
      throw ApiException(
        _extractError(res.body, 'Scan details not found.'),
        statusCode: res.statusCode,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Failed to retrieve scan details.');
    }
  }

  Future<void> deleteScan(
    String baseUrl,
    String scanId, {
    int timeoutSeconds = 15,
  }) async {
    final uri = Uri.parse('${_clean(baseUrl)}/api/v1/scans/$scanId');
    final res = await _client
        .delete(uri)
        .timeout(Duration(seconds: timeoutSeconds));
    if (res.statusCode != 204 && res.statusCode != 200) {
      throw ApiException(
        _extractError(res.body, 'Could not delete scan.'),
        statusCode: res.statusCode,
      );
    }
  }

  Future<Uint8List> downloadReport(
    String baseUrl,
    String scanId,
    String format, {
    int timeoutSeconds = 25,
  }) async {
    final safeFormat = format == 'pdf' ? 'pdf' : 'json';
    final uri =
        Uri.parse('${_clean(baseUrl)}/api/v1/scans/$scanId/report/$safeFormat');
    try {
      final res = await _client
          .get(uri)
          .timeout(Duration(seconds: timeoutSeconds));
      if (res.statusCode == 200) {
        return res.bodyBytes;
      }
      throw ApiException(
        _extractError(res.body, 'Report export failed (HTTP ${res.statusCode}).'),
        statusCode: res.statusCode,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Unable to download report from backend.');
    }
  }

  String _extractError(String body, String fallback) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map<String, dynamic> && parsed['detail'] is String) {
        return parsed['detail'] as String;
      }
    } catch (_) {}
    return fallback;
  }
}
