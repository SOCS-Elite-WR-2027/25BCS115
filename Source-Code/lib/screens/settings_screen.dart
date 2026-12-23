import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/url_validator.dart';
import '../state/app_controller.dart';

class SettingsScreen extends StatefulWidget {
  final AppController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _apiCtrl;
  late double _timeout;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _apiCtrl = TextEditingController(text: widget.controller.apiBaseUrl);
    _timeout = widget.controller.timeoutSeconds.toDouble();
  }

  @override
  void dispose() {
    _apiCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final err = UrlValidator.validateApiBaseUrl(_apiCtrl.text);
    setState(() => _validationError = err);
    if (err != null) return;

    await widget.controller.updateSettings(
      apiBaseUrl: _apiCtrl.text,
      timeoutSeconds: _timeout.round(),
    );
    if (!mounted) return;
    final ok = widget.controller.health?.healthy == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Settings saved & backend connected!'
              : 'Settings saved, but backend is currently unreachable.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final health = c.health;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Backend API Configuration',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Default value comes from --dart-define=API_BASE_URL at build time. Override it here to point to your deployed FastAPI server.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: dark
                        ? AppColors.darkMutedText
                        : AppColors.lightMutedText,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _apiCtrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'FastAPI Base URL',
                    hintText: 'https://your-accessaudit-api.example.com',
                    prefixIcon: const Icon(Icons.dns_outlined),
                    errorText: _validationError,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Scan Timeout: ${_timeout.round()} seconds',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Slider(
                  value: _timeout,
                  min: 15,
                  max: 120,
                  divisions: 21,
                  label: '${_timeout.round()}s',
                  onChanged: (v) => setState(() => _timeout = v),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save & Test Connection'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        _apiCtrl.text = AppConfig.defaultApiBaseUrl;
                      },
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('Reset Default'),
                    ),
                  ],
                ),
                if (health != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    health.healthy
                        ? 'Connected: ${health.service} v${health.version} (Playwright: ${health.playwrightReady}, axe-core: ${health.axeReady}, ReportLab: ${health.reportlabReady})'
                        : 'Status: ${health.error ?? "Offline"}',
                    style: TextStyle(
                      fontSize: 12,
                      color: health.healthy
                          ? (dark ? AppColors.passGreenDark : AppColors.passGreen)
                          : AppColors.severityColor('moderate', dark: dark),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Appearance',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                  ],
                  selected: {c.themeMode},
                  onSelectionChanged: (s) => c.setThemeMode(s.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Local Cache & About',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  '${AppConfig.appName} v${AppConfig.appVersion} (com.accessaudit.app)',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  AppConfig.disclaimer,
                  style: TextStyle(
                    fontSize: 12,
                    color: dark
                        ? AppColors.darkMutedText
                        : AppColors.lightMutedText,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    await c.clearLocalCache();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Local history cache cleared.')),
                    );
                  },
                  icon: const Icon(Icons.cleaning_services_outlined),
                  label: const Text('Clear Offline Cache'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
