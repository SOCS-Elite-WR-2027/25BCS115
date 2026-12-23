import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../models/scan_models.dart';

/// Brand shield mark rendered cleanly in Flutter vector canvas.
class AccessAuditLogo extends StatelessWidget {
  final double size;
  final bool showText;

  const AccessAuditLogo({super.key, this.size = 34, this.showText = true});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.deepNavy,
            borderRadius: BorderRadius.circular(size * 0.24),
            border: Border.all(color: AppColors.actionBlue, width: 1.5),
          ),
          child: Icon(
            Icons.verified_user_rounded,
            color: AppColors.skyAccent,
            size: size * 0.62,
          ),
        ),
        if (showText) ...[
          const SizedBox(width: 10),
          Text(
            'AccessAudit',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: dark ? AppColors.darkText : AppColors.deepNavy,
            ),
          ),
        ],
      ],
    );
  }
}

class MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final String? subtitle;

  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: dark ? 0.2 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: accent),
                ),
                const Spacer(),
                if (subtitle != null)
                  Flexible(
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: dark
                            ? AppColors.darkMutedText
                            : AppColors.lightMutedText,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: dark
                    ? AppColors.darkMutedText
                    : AppColors.lightMutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SeverityBadge extends StatelessWidget {
  final String severity;

  const SeverityBadge({super.key, required this.severity});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = AppColors.severityColor(severity, dark: dark);
    final bg = AppColors.severityBackground(severity, dark: dark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        severity.toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: fg,
        ),
      ),
    );
  }
}

class BackendStatusBanner extends StatelessWidget {
  final HealthStatus? health;
  final String apiBaseUrl;
  final VoidCallback onConfigure;
  final VoidCallback onRetry;

  const BackendStatusBanner({
    super.key,
    required this.health,
    required this.apiBaseUrl,
    required this.onConfigure,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ok = health?.healthy == true;
    final accent = ok
        ? (dark ? AppColors.passGreenDark : AppColors.passGreen)
        : (dark ? const Color(0xFFFACC15) : AppColors.moderate);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: dark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            color: accent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ok
                      ? 'Backend Connected (${health?.service ?? "FastAPI"})'
                      : 'Backend Not Reachable',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: dark ? AppColors.darkText : AppColors.lightText,
                  ),
                ),
                Text(
                  apiBaseUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: dark
                        ? AppColors.darkMutedText
                        : AppColors.lightMutedText,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Retry backend check',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 19),
          ),
          TextButton(
            onPressed: onConfigure,
            child: const Text('Settings'),
          ),
        ],
      ),
    );
  }
}

/// Expandable issue card with WCAG info, selector, evidence, and copyable code fix.
class IssueDetailCard extends StatelessWidget {
  final AccessibilityIssue issue;

  const IssueDetailCard({super.key, required this.issue});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        shape: const Border(),
        title: Row(
          children: [
            SeverityBadge(severity: issue.severity),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: dark
                    ? AppColors.darkSurfaceElevated
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                'WCAG ${issue.wcagCriterion} (${issue.wcagLevel})',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            issue.title,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              issue.description,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: dark
                    ? AppColors.darkMutedText
                    : AppColors.lightMutedText,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                label: Text('Source: ${issue.source}',
                    style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                label: Text('Confidence: ${issue.confidence}',
                    style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
              ),
              if (issue.selector != null && issue.selector!.isNotEmpty)
                Chip(
                  label: Text(
                    issue.selector!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (issue.beforeCode != null && issue.beforeCode!.isNotEmpty) ...[
            const SizedBox(height: 10),
            _CodeSnippetBox(
              label: 'Before',
              code: issue.beforeCode!,
              accent: AppColors.severityColor('critical', dark: dark),
            ),
          ],
          if (issue.afterCode != null && issue.afterCode!.isNotEmpty) ...[
            const SizedBox(height: 8),
            _CodeSnippetBox(
              label: 'Suggested Fix (${issue.fixType})',
              code: issue.afterCode!,
              accent: dark ? AppColors.passGreenDark : AppColors.passGreen,
            ),
          ],
          if (issue.fixExplanation != null &&
              issue.fixExplanation!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                issue.fixExplanation!,
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeSnippetBox extends StatelessWidget {
  final String label;
  final String code;
  final Color accent;

  const _CodeSnippetBox({
    required this.label,
    required this.code,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Copy snippet',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.copy_rounded, size: 15),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Code snippet copied to clipboard.'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            code,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
