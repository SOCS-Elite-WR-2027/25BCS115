import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/scan_models.dart';
import '../state/app_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/score_gauge.dart';

class ResultsScreen extends StatefulWidget {
  final AppController controller;

  const ResultsScreen({super.key, required this.controller});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  String _selectedCategory = 'all';
  String _selectedSeverity = 'all';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _export(ScanDetail scan, String format) async {
    try {
      final pathOrMsg = await widget.controller.exportReport(scan, format);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Exported ${format.toUpperCase()}: $pathOrMsg'),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final scan = c.activeScan;
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (scan == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.assessment_outlined,
                size: 52,
                color:
                    dark ? AppColors.darkMutedText : AppColors.lightMutedText,
              ),
              const SizedBox(height: 12),
              const Text(
                'No scan selected',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Start a live website scan or pick a past scan from History to view detailed WCAG findings and code fixes.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => c.selectNav(1),
                icon: const Icon(Icons.scanner_rounded),
                label: const Text('Go to Scanner'),
              ),
            ],
          ),
        ),
      );
    }

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = scan.issues.where((i) {
      if (_selectedCategory != 'all' && i.source != _selectedCategory) {
        return false;
      }
      if (_selectedSeverity != 'all' &&
          i.severity.toLowerCase() != _selectedSeverity) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay =
            '${i.title} ${i.description} ${i.wcagCriterion} ${i.selector ?? ''}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    final altCount = scan.issuesBySource('alt_text').length;
    final contrastCount = scan.issuesBySource('contrast').length;
    final formCount = scan.issuesBySource('form').length;
    final kbCount = scan.issuesBySource('keyboard').length;
    final axeCount = scan.issuesBySource('axe').length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Score & overview card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ScoreGauge(score: scan.scoreOverall, size: 112),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scan.pageTitle?.isNotEmpty == true
                                ? scan.pageTitle!
                                : scan.displayUrl,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            scan.displayUrl,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: dark
                                  ? AppColors.darkMutedText
                                  : AppColors.lightMutedText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _CountPill('Critical', scan.criticalCount,
                                  AppColors.severityColor('critical', dark: dark)),
                              _CountPill('Serious', scan.seriousCount,
                                  AppColors.severityColor('serious', dark: dark)),
                              _CountPill('Passed', scan.passedCount,
                                  dark ? AppColors.passGreenDark : AppColors.passGreen),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: c.exportingReport
                          ? null
                          : () => _export(scan, 'pdf'),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Export PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: c.exportingReport
                          ? null
                          : () => _export(scan, 'json'),
                      icon: const Icon(Icons.data_object_rounded, size: 18),
                      label: const Text('Export JSON'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Category Breakdown
        if (scan.scoreBreakdown.isNotEmpty) ...[
          const Text(
            'Category Breakdown',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: scan.scoreBreakdown.map((cat) {
                  final val = cat.score == null ? 0.0 : cat.score! / 100.0;
                  final col = AppColors.scoreColor(cat.score, dark: dark);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cat.category,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              cat.score == null ? 'N/A' : '${cat.score}%',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: col,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: val,
                            minHeight: 7,
                            color: col,
                            backgroundColor: dark
                                ? AppColors.darkBorder
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Passed: ${cat.passed} · Failed: ${cat.failed} · Incomplete: ${cat.incomplete} · Review: ${cat.manualReview}',
                          style: TextStyle(
                            fontSize: 11,
                            color: dark
                                ? AppColors.darkMutedText
                                : AppColors.lightMutedText,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        // Findings filter chips
        const Text(
          'Findings & Code-Level Fixes',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search violations, selectors, WCAG criteria...',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _catChip('all', 'All (${scan.issues.length})'),
              _catChip('alt_text', 'Alt Text ($altCount)'),
              _catChip('contrast', 'Contrast ($contrastCount)'),
              _catChip('form', 'Forms ($formCount)'),
              _catChip('keyboard', 'Keyboard ($kbCount)'),
              _catChip('axe', 'WCAG/ARIA ($axeCount)'),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['all', 'critical', 'serious', 'moderate', 'minor']
                .map((sev) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          sev == 'all'
                              ? 'All Severities'
                              : sev.toUpperCase(),
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: _selectedSeverity == sev,
                        onSelected: (_) =>
                            setState(() => _selectedSeverity = sev),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No findings match the current filter.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          ...filtered.map((issue) => IssueDetailCard(issue: issue)),
      ],
    );
  }

  Widget _catChip(String value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        selected: _selectedCategory == value,
        onSelected: (_) => setState(() => _selectedCategory = value),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _CountPill(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
