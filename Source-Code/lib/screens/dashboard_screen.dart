import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_colors.dart';
import '../state/app_controller.dart';
import '../widgets/common_widgets.dart';

class DashboardScreen extends StatefulWidget {
  final AppController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _urlCtrl = TextEditingController();

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuickScan() async {
    final c = widget.controller;
    await c.startScan(rawUrl: _urlCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final avgScore = c.averageScore;

    return RefreshIndicator(
      onRefresh: () async {
        await c.refreshHealth();
        await c.refreshHistory();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final gridCols = isWide ? 4 : 2;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              BackendStatusBanner(
                health: c.health,
                apiBaseUrl: c.apiBaseUrl,
                onConfigure: () => c.selectNav(5),
                onRetry: () => c.refreshHealth(),
              ),
              if (AppConfig.isConfiguredPlaceholder(c.apiBaseUrl)) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.actionBlue.withValues(alpha: dark ? 0.16 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.actionBlue.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 18, color: AppColors.actionBlue),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Configure your deployed FastAPI backend URL in Settings before running live scans.',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              // Hero quick-scan card
              Card(
                color: AppColors.deepNavy,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'WCAG 2.2 AA Accessibility Checker',
                        style: TextStyle(
                          color: AppColors.skyAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Audit any public website directly from Android.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (isWide)
                        Row(
                          children: [
                            Expanded(child: _buildUrlField()),
                            const SizedBox(width: 10),
                            _buildScanButton(c),
                          ],
                        )
                      else ...[
                        _buildUrlField(),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: _buildScanButton(c),
                        ),
                      ],
                      if (c.isScanning) ...[
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: c.scanProgress,
                          backgroundColor: Colors.white24,
                          color: AppColors.skyAccent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c.scanStage,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                      if (c.scanError != null && !c.isScanning) ...[
                        const SizedBox(height: 10),
                        Text(
                          c.scanError!,
                          style: const TextStyle(
                            color: Color(0xFFFCA5A5),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // KPI metrics grid
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: gridCols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: isWide ? 1.55 : 1.38,
                children: [
                  MetricCard(
                    label: 'Total Scans',
                    value: '${c.history.length}',
                    icon: Icons.radar_rounded,
                    accent: dark ? AppColors.skyAccent : AppColors.actionBlue,
                  ),
                  MetricCard(
                    label: 'Avg Score',
                    value: avgScore == null ? '—' : '${avgScore.round()}',
                    icon: Icons.speed_rounded,
                    accent: AppColors.scoreColor(avgScore?.round(), dark: dark),
                    subtitle: '0–100',
                  ),
                  MetricCard(
                    label: 'Violations',
                    value: '${c.totalViolationsAcrossHistory}',
                    icon: Icons.warning_amber_rounded,
                    accent: AppColors.severityColor('serious', dark: dark),
                  ),
                  MetricCard(
                    label: 'Critical',
                    value: '${c.totalCriticalAcrossHistory}',
                    icon: Icons.error_outline_rounded,
                    accent: AppColors.severityColor('critical', dark: dark),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text(
                    'Recent Scans',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => c.selectNav(3),
                    child: const Text('View History'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (c.history.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          size: 40,
                          color: dark
                              ? AppColors.darkMutedText
                              : AppColors.lightMutedText,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No real scans recorded yet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enter a website URL above to run a live WCAG 2.2 AA scan via your FastAPI backend. No sample data is shown.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: dark
                                ? AppColors.darkMutedText
                                : AppColors.lightMutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...c.history.take(5).map((scan) {
                  final scoreCol =
                      AppColors.scoreColor(scan.scoreOverall, dark: dark);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: scoreCol.withValues(alpha: 0.16),
                        child: Text(
                          scan.scoreOverall == null
                              ? '—'
                              : '${scan.scoreOverall}',
                          style: TextStyle(
                            color: scoreCol,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      title: Text(
                        scan.pageTitle?.isNotEmpty == true
                            ? scan.pageTitle!
                            : scan.displayUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${scan.displayUrl}\n${scan.totalViolations} violations · ${scan.criticalCount} critical',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => c.openScanById(scan.id),
                    ),
                  );
                }),
              const SizedBox(height: 12),
              Text(
                AppConfig.disclaimer,
                style: TextStyle(
                  fontSize: 11,
                  color: dark
                      ? AppColors.darkMutedText
                      : AppColors.lightMutedText,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUrlField() {
    return TextField(
      controller: _urlCtrl,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.go,
      onSubmitted: (_) => _submitQuickScan(),
      style: const TextStyle(color: AppColors.lightText),
      decoration: const InputDecoration(
        hintText: 'https://example.com',
        hintStyle: TextStyle(color: Color(0xFF64748B)),
        prefixIcon: Icon(Icons.language_rounded, color: AppColors.deepNavy),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }

  Widget _buildScanButton(AppController c) {
    return FilledButton.icon(
      onPressed: c.isScanning ? null : _submitQuickScan,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.actionBlue,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      ),
      icon: c.isScanning
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.play_arrow_rounded),
      label: Text(c.isScanning ? 'Scanning...' : 'Start Scan'),
    );
  }
}
