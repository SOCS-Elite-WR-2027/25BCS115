import 'dart:async';

import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/utils/url_validator.dart';
import '../models/scan_models.dart';
import '../services/api_service.dart';
import '../services/local_cache_service.dart';
import '../services/report_export_service.dart';

/// Central application state managing settings, backend health, scanning,
/// history, results, and report exports.
class AppController extends ChangeNotifier {
  final ApiService _api;
  final LocalCacheService _cache;
  final ReportExportService _exporter;

  AppController({
    ApiService? api,
    LocalCacheService? cache,
    ReportExportService? exporter,
  })  : _api = api ?? ApiService(),
        _cache = cache ?? LocalCacheService(),
        _exporter = exporter ?? ReportExportService();

  bool _initialized = false;
  bool get initialized => _initialized;

  String _apiBaseUrl = AppConfig.defaultApiBaseUrl;
  String get apiBaseUrl => _apiBaseUrl;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  int _timeoutSeconds = AppConfig.defaultTimeoutSeconds;
  int get timeoutSeconds => _timeoutSeconds;

  int _selectedNavIndex = 0;
  int get selectedNavIndex => _selectedNavIndex;

  HealthStatus? _health;
  HealthStatus? get health => _health;

  bool _checkingHealth = false;
  bool get checkingHealth => _checkingHealth;

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  String _scanStage = '';
  String get scanStage => _scanStage;

  double _scanProgress = 0.0;
  double get scanProgress => _scanProgress;

  String? _scanError;
  String? get scanError => _scanError;

  bool _loadingHistory = false;
  bool get loadingHistory => _loadingHistory;

  String? _historyError;
  String? get historyError => _historyError;

  List<ScanSummary> _history = [];
  List<ScanSummary> get history => _history;

  ScanDetail? _activeScan;
  ScanDetail? get activeScan => _activeScan;

  bool _exportingReport = false;
  bool get exportingReport => _exportingReport;

  Timer? _progressTimer;

  Future<void> init() async {
    if (_initialized) return;
    _apiBaseUrl = await _cache.getApiBaseUrl();
    _themeMode = await _cache.getThemeMode();
    _timeoutSeconds = await _cache.getTimeoutSeconds();
    _history = await _cache.getCachedHistory();
    _initialized = true;
    notifyListeners();

    unawaited(refreshHealth());
    unawaited(refreshHistory());
  }

  void selectNav(int index) {
    if (_selectedNavIndex == index) return;
    _selectedNavIndex = index;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _cache.setThemeMode(mode);
    notifyListeners();
  }

  Future<void> updateSettings({
    required String apiBaseUrl,
    required int timeoutSeconds,
  }) async {
    final cleaned = apiBaseUrl.trim().endsWith('/')
        ? apiBaseUrl.trim().substring(0, apiBaseUrl.trim().length - 1)
        : apiBaseUrl.trim();
    _apiBaseUrl = cleaned;
    _timeoutSeconds = timeoutSeconds.clamp(10, 120);
    await _cache.setApiBaseUrl(_apiBaseUrl);
    await _cache.setTimeoutSeconds(_timeoutSeconds);
    notifyListeners();
    await refreshHealth();
    await refreshHistory();
  }

  Future<void> clearLocalCache() async {
    await _cache.clearCache();
    _history = [];
    notifyListeners();
  }

  Future<HealthStatus> refreshHealth() async {
    _checkingHealth = true;
    notifyListeners();
    final status = await _api.checkHealth(_apiBaseUrl);
    _health = status;
    _checkingHealth = false;
    notifyListeners();
    return status;
  }

  Future<void> refreshHistory({String? search, String sort = 'created_at'}) async {
    _loadingHistory = true;
    _historyError = null;
    notifyListeners();
    try {
      final list = await _api.listScans(
        _apiBaseUrl,
        search: search,
        sort: sort,
        timeoutSeconds: 15,
      );
      _history = list;
      await _cache.saveCachedHistory(list);
    } on ApiException catch (e) {
      _historyError = e.message;
    } catch (_) {
      _historyError = 'Unable to reach backend for scan history.';
    } finally {
      _loadingHistory = false;
      notifyListeners();
    }
  }

  Future<ScanDetail?> startScan({
    required String rawUrl,
    bool checkKeyboard = true,
  }) async {
    if (_isScanning) return null;

    final validationError = UrlValidator.validateTargetUrl(rawUrl);
    if (validationError != null) {
      _scanError = validationError;
      notifyListeners();
      return null;
    }

    final normalizedUrl = UrlValidator.normalizeUrl(rawUrl);
    _isScanning = true;
    _scanError = null;
    _scanProgress = 0.08;
    _scanStage = 'Validating URL & SSRF safeguards...';
    notifyListeners();

    final stages = [
      (0.22, 'Launching headless Chromium context...'),
      (0.40, 'Loading page & inspecting DOM...'),
      (0.58, 'Running axe-core WCAG 2.2 AA rules...'),
      (0.74, 'Checking alt text, contrast & form labels...'),
      (0.88, 'Analyzing keyboard focus & computing score...'),
    ];
    var step = 0;
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (!_isScanning || step >= stages.length) return;
      _scanProgress = stages[step].$1;
      _scanStage = stages[step].$2;
      step++;
      notifyListeners();
    });

    try {
      final result = await _api.startScan(
        _apiBaseUrl,
        targetUrl: normalizedUrl,
        checkKeyboard: checkKeyboard,
        timeoutSeconds: _timeoutSeconds,
      );
      _progressTimer?.cancel();
      _scanProgress = 1.0;
      _scanStage = 'Scan complete';
      _activeScan = result;

      // Update local history immediately
      _history = [result, ..._history.where((s) => s.id != result.id)];
      await _cache.saveCachedHistory(_history);
      _selectedNavIndex = 2; // Open Results tab
      return result;
    } on ApiException catch (e) {
      _scanError = e.message;
      return null;
    } catch (_) {
      _scanError = 'Unexpected error during scan. Check backend logs.';
      return null;
    } finally {
      _progressTimer?.cancel();
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<ScanDetail?> openScanById(String scanId) async {
    _scanError = null;
    try {
      final detail = await _api.getScanDetail(_apiBaseUrl, scanId);
      _activeScan = detail;
      _selectedNavIndex = 2; // Results tab
      notifyListeners();
      return detail;
    } on ApiException catch (e) {
      _scanError = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<bool> deleteScan(String scanId) async {
    try {
      await _api.deleteScan(_apiBaseUrl, scanId);
      _history = _history.where((s) => s.id != scanId).toList();
      if (_activeScan?.id == scanId) _activeScan = null;
      await _cache.saveCachedHistory(_history);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String> exportReport(ScanSummary scan, String format) async {
    _exportingReport = true;
    notifyListeners();
    try {
      final safeFmt = format == 'pdf' ? 'pdf' : 'json';
      final bytes = await _api.downloadReport(_apiBaseUrl, scan.id, safeFmt);
      final shortId = scan.id.length >= 8 ? scan.id.substring(0, 8) : scan.id;
      final filename = 'accessaudit-$shortId.$safeFmt';
      final mime =
          safeFmt == 'pdf' ? 'application/pdf' : 'application/json';
      final result = await _exporter.saveAndShare(
        bytes: bytes,
        filename: filename,
        mimeType: mime,
      );
      return result;
    } finally {
      _exportingReport = false;
      notifyListeners();
    }
  }

  int get totalViolationsAcrossHistory =>
      _history.fold(0, (sum, s) => sum + s.totalViolations);

  int get totalCriticalAcrossHistory =>
      _history.fold(0, (sum, s) => sum + s.criticalCount);

  double? get averageScore {
    final scored = _history
        .where((s) => s.scoreOverall != null)
        .map((s) => s.scoreOverall!)
        .toList();
    if (scored.isEmpty) return null;
    return scored.reduce((a, b) => a + b) / scored.length;
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    super.dispose();
  }
}
