import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../state/app_controller.dart';
import '../widgets/common_widgets.dart';

class ScannerScreen extends StatefulWidget {
  final AppController controller;

  const ScannerScreen({super.key, required this.controller});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _urlCtrl = TextEditingController();
  bool _checkKeyboard = true;

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    await widget.controller.startScan(
      rawUrl: _urlCtrl.text,
      checkKeyboard: _checkKeyboard,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        BackendStatusBanner(
          health: c.health,
          apiBaseUrl: c.apiBaseUrl,
          onConfigure: () => c.selectNav(5),
          onRetry: () => c.refreshHealth(),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'New Accessibility Scan',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Runs Playwright Chromium + axe-core + custom checks for missing alt text, colour contrast, form labels, and keyboard focus.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: dark
                        ? AppColors.darkMutedText
                        : AppColors.lightMutedText,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Website URL',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlCtrl,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _start(),
                  enabled: !c.isScanning,
                  decoration: const InputDecoration(
                    hintText: 'https://example.com',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _checkKeyboard,
                  onChanged: c.isScanning
                      ? null
                      : (v) => setState(() => _checkKeyboard = v),
                  title: const Text(
                    'Bounded Keyboard Traversal',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Tests Tab/Shift+Tab focus order, traps, and visible focus rings.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: c.isScanning ? null : _start,
                    icon: c.isScanning
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.scanner_rounded),
                    label: Text(
                      c.isScanning ? 'Scanning Website...' : 'Start Scanning',
                    ),
                  ),
                ),
                if (c.isScanning) ...[
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: c.scanProgress,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.hourglass_top_rounded, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          c.scanStage,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${(c.scanProgress * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
                if (c.scanError != null && !c.isScanning) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.severityBackground('critical', dark: dark),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.severityColor('critical', dark: dark)
                            .withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.severityColor('critical', dark: dark),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.scanError!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.severityColor('critical',
                                  dark: dark),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'What AccessAudit Checks',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 10),
                _CheckItem(
                  icon: Icons.image_not_supported_outlined,
                  title: 'Missing Alt Text (WCAG 1.1.1)',
                  subtitle: 'Missing attributes, empty linked images, filename placeholders.',
                ),
                _CheckItem(
                  icon: Icons.contrast_rounded,
                  title: 'Colour Contrast (WCAG 1.4.3)',
                  subtitle: 'Computed luminance ratios vs 4.5:1 normal / 3.0:1 large AA thresholds.',
                ),
                _CheckItem(
                  icon: Icons.input_rounded,
                  title: 'Unlabelled Form Fields (WCAG 3.3.2 / 4.1.2)',
                  subtitle: 'Checks <label for>, aria-label, aria-labelledby, and button names.',
                ),
                _CheckItem(
                  icon: Icons.keyboard_alt_outlined,
                  title: 'Keyboard Accessibility (WCAG 2.1.1 / 2.1.2 / 2.4.7)',
                  subtitle: 'Focus traps, missing focus rings, positive tabindex, clickable divs.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _CheckItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: AppColors.actionBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                Text(subtitle, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
