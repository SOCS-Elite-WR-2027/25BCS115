import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/scan_models.dart';
import '../state/app_controller.dart';

class ReportsScreen extends StatelessWidget {
  final AppController controller;

  const ReportsScreen({super.key, required this.controller});

  Future<void> _export(
    BuildContext context,
    ScanSummary scan,
    String format,
  ) async {
    try {
      final pathOrMsg = await controller.exportReport(scan, format);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${format.toUpperCase()} report exported: $pathOrMsg'),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (c.history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.file_download_outlined,
                size: 52,
                color:
                    dark ? AppColors.darkMutedText : AppColors.lightMutedText,
              ),
              const SizedBox(height: 12),
              const Text(
                'No reports available yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Run a scan to generate downloadable PDF and JSON accessibility reports from the FastAPI backend.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => c.selectNav(1),
                icon: const Icon(Icons.scanner_rounded),
                label: const Text('Start a Scan'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Export Accessibility Reports',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Reports are generated directly by the FastAPI backend using ReportLab (PDF) and structured JSON.',
          style: TextStyle(
            fontSize: 12.5,
            color: dark ? AppColors.darkMutedText : AppColors.lightMutedText,
          ),
        ),
        if (c.exportingReport) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: 16),
        ...c.history.map((scan) {
          final col = AppColors.scoreColor(scan.scoreOverall, dark: dark);
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          scan.pageTitle?.isNotEmpty == true
                              ? scan.pageTitle!
                              : scan.displayUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        scan.scoreOverall == null
                            ? 'N/A'
                            : '${scan.scoreOverall}/100',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: col,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${scan.displayUrl} · ${scan.totalViolations} violations',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: dark
                          ? AppColors.darkMutedText
                          : AppColors.lightMutedText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: c.exportingReport
                            ? null
                            : () => _export(context, scan, 'pdf'),
                        icon:
                            const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        label: const Text('PDF Report'),
                      ),
                      OutlinedButton.icon(
                        onPressed: c.exportingReport
                            ? null
                            : () => _export(context, scan, 'json'),
                        icon: const Icon(Icons.data_object_rounded, size: 18),
                        label: const Text('JSON Report'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
