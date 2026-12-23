/// Data models matching the AccessAudit FastAPI JSON contracts.
class CategoryScore {
  final String category;
  final int? score;
  final int passed;
  final int failed;
  final int incomplete;
  final int manualReview;
  final double weight;

  const CategoryScore({
    required this.category,
    required this.score,
    required this.passed,
    required this.failed,
    required this.incomplete,
    required this.manualReview,
    required this.weight,
  });

  factory CategoryScore.fromJson(Map<String, dynamic> json) => CategoryScore(
        category: json['category'] as String? ?? 'Other',
        score: (json['score'] as num?)?.toInt(),
        passed: (json['passed'] as num?)?.toInt() ?? 0,
        failed: (json['failed'] as num?)?.toInt() ?? 0,
        incomplete: (json['incomplete'] as num?)?.toInt() ?? 0,
        manualReview: (json['manual_review'] as num?)?.toInt() ?? 0,
        weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toJson() => {
        'category': category,
        'score': score,
        'passed': passed,
        'failed': failed,
        'incomplete': incomplete,
        'manual_review': manualReview,
        'weight': weight,
      };
}

class AccessibilityIssue {
  final int id;
  final String source;
  final String ruleId;
  final String title;
  final String description;
  final String severity;
  final String confidence;
  final String wcagCriterion;
  final String wcagLevel;
  final String? selector;
  final Map<String, dynamic> evidence;
  final String? beforeCode;
  final String? afterCode;
  final String? fixExplanation;
  final String fixType;

  const AccessibilityIssue({
    required this.id,
    required this.source,
    required this.ruleId,
    required this.title,
    required this.description,
    required this.severity,
    required this.confidence,
    required this.wcagCriterion,
    required this.wcagLevel,
    this.selector,
    this.evidence = const {},
    this.beforeCode,
    this.afterCode,
    this.fixExplanation,
    this.fixType = 'illustrative',
  });

  factory AccessibilityIssue.fromJson(Map<String, dynamic> json) =>
      AccessibilityIssue(
        id: (json['id'] as num?)?.toInt() ?? 0,
        source: json['source'] as String? ?? 'axe',
        ruleId: json['rule_id'] as String? ?? 'rule',
        title: json['title'] as String? ?? 'Accessibility Finding',
        description: json['description'] as String? ?? '',
        severity: json['severity'] as String? ?? 'moderate',
        confidence: json['confidence'] as String? ?? 'confirmed',
        wcagCriterion: json['wcag_criterion'] as String? ?? '4.1.2',
        wcagLevel: json['wcag_level'] as String? ?? 'AA',
        selector: json['selector'] as String?,
        evidence: (json['evidence'] as Map<String, dynamic>?) ?? const {},
        beforeCode: json['before_code'] as String?,
        afterCode: json['after_code'] as String?,
        fixExplanation: json['fix_explanation'] as String?,
        fixType: json['fix_type'] as String? ?? 'illustrative',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'rule_id': ruleId,
        'title': title,
        'description': description,
        'severity': severity,
        'confidence': confidence,
        'wcag_criterion': wcagCriterion,
        'wcag_level': wcagLevel,
        'selector': selector,
        'evidence': evidence,
        'before_code': beforeCode,
        'after_code': afterCode,
        'fix_explanation': fixExplanation,
        'fix_type': fixType,
      };
}

class ScanSummary {
  final String id;
  final String requestedUrl;
  final String? finalUrl;
  final String? pageTitle;
  final String status;
  final String? errorMessage;
  final int? scoreOverall;
  final int totalViolations;
  final int criticalCount;
  final int seriousCount;
  final int moderateCount;
  final int minorCount;
  final int passedCount;
  final int incompleteCount;
  final int manualReviewCount;
  final int? durationMs;
  final DateTime createdAt;
  final DateTime? completedAt;

  const ScanSummary({
    required this.id,
    required this.requestedUrl,
    this.finalUrl,
    this.pageTitle,
    required this.status,
    this.errorMessage,
    this.scoreOverall,
    this.totalViolations = 0,
    this.criticalCount = 0,
    this.seriousCount = 0,
    this.moderateCount = 0,
    this.minorCount = 0,
    this.passedCount = 0,
    this.incompleteCount = 0,
    this.manualReviewCount = 0,
    this.durationMs,
    required this.createdAt,
    this.completedAt,
  });

  String get displayUrl => finalUrl ?? requestedUrl;

  factory ScanSummary.fromJson(Map<String, dynamic> json) => ScanSummary(
        id: json['id'] as String,
        requestedUrl: json['requested_url'] as String,
        finalUrl: json['final_url'] as String?,
        pageTitle: json['page_title'] as String?,
        status: json['status'] as String? ?? 'completed',
        errorMessage: json['error_message'] as String?,
        scoreOverall: (json['score_overall'] as num?)?.toInt(),
        totalViolations: (json['total_violations'] as num?)?.toInt() ?? 0,
        criticalCount: (json['critical_count'] as num?)?.toInt() ?? 0,
        seriousCount: (json['serious_count'] as num?)?.toInt() ?? 0,
        moderateCount: (json['moderate_count'] as num?)?.toInt() ?? 0,
        minorCount: (json['minor_count'] as num?)?.toInt() ?? 0,
        passedCount: (json['passed_count'] as num?)?.toInt() ?? 0,
        incompleteCount: (json['incomplete_count'] as num?)?.toInt() ?? 0,
        manualReviewCount: (json['manual_review_count'] as num?)?.toInt() ?? 0,
        durationMs: (json['duration_ms'] as num?)?.toInt(),
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
        completedAt: json['completed_at'] != null
            ? DateTime.tryParse(json['completed_at'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'requested_url': requestedUrl,
        'final_url': finalUrl,
        'page_title': pageTitle,
        'status': status,
        'error_message': errorMessage,
        'score_overall': scoreOverall,
        'total_violations': totalViolations,
        'critical_count': criticalCount,
        'serious_count': seriousCount,
        'moderate_count': moderateCount,
        'minor_count': minorCount,
        'passed_count': passedCount,
        'incomplete_count': incompleteCount,
        'manual_review_count': manualReviewCount,
        'duration_ms': durationMs,
        'created_at': createdAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
      };
}

class ScanDetail extends ScanSummary {
  final String disclaimer;
  final List<CategoryScore> scoreBreakdown;
  final Map<String, dynamic> wcagSummary;
  final List<AccessibilityIssue> issues;

  const ScanDetail({
    required super.id,
    required super.requestedUrl,
    super.finalUrl,
    super.pageTitle,
    required super.status,
    super.errorMessage,
    super.scoreOverall,
    super.totalViolations,
    super.criticalCount,
    super.seriousCount,
    super.moderateCount,
    super.minorCount,
    super.passedCount,
    super.incompleteCount,
    super.manualReviewCount,
    super.durationMs,
    required super.createdAt,
    super.completedAt,
    this.disclaimer = '',
    this.scoreBreakdown = const [],
    this.wcagSummary = const {},
    this.issues = const [],
  });

  List<AccessibilityIssue> issuesBySource(String source) =>
      issues.where((i) => i.source == source).toList();

  factory ScanDetail.fromJson(Map<String, dynamic> json) {
    final summary = ScanSummary.fromJson(json);
    final breakdownRaw = json['score_breakdown'] as List<dynamic>? ?? const [];
    final issuesRaw = json['issues'] as List<dynamic>? ?? const [];
    return ScanDetail(
      id: summary.id,
      requestedUrl: summary.requestedUrl,
      finalUrl: summary.finalUrl,
      pageTitle: summary.pageTitle,
      status: summary.status,
      errorMessage: summary.errorMessage,
      scoreOverall: summary.scoreOverall,
      totalViolations: summary.totalViolations,
      criticalCount: summary.criticalCount,
      seriousCount: summary.seriousCount,
      moderateCount: summary.moderateCount,
      minorCount: summary.minorCount,
      passedCount: summary.passedCount,
      incompleteCount: summary.incompleteCount,
      manualReviewCount: summary.manualReviewCount,
      durationMs: summary.durationMs,
      createdAt: summary.createdAt,
      completedAt: summary.completedAt,
      disclaimer: json['disclaimer'] as String? ?? '',
      scoreBreakdown: breakdownRaw
          .map((e) => CategoryScore.fromJson(e as Map<String, dynamic>))
          .toList(),
      wcagSummary: (json['wcag_summary'] as Map<String, dynamic>?) ?? const {},
      issues: issuesRaw
          .map((e) => AccessibilityIssue.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class HealthStatus {
  final bool healthy;
  final String service;
  final String version;
  final bool playwrightReady;
  final bool reportlabReady;
  final bool axeReady;
  final String? error;

  const HealthStatus({
    required this.healthy,
    this.service = 'AccessAudit API',
    this.version = '',
    this.playwrightReady = false,
    this.reportlabReady = false,
    this.axeReady = false,
    this.error,
  });
}
